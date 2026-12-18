// PriceCheck shop server.
// Runs on the shop's laptop. Customers' phones connect over the shop Wi-Fi (no internet needed).
// Customer app:  http://<laptop-address>:8080/
// Owner app:     http://<laptop-address>:8080/admin   (or http://localhost:8080/admin on the laptop)

const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const crypto = require('crypto');

const PORT = +process.env.PORT || 8080;
const DIR = __dirname;
const PUB = path.join(DIR, 'public');
const DATA = path.join(DIR, 'data.json');
const BACKUPS = path.join(DIR, 'backups');

/* ---------------- data ---------------- */
const fresh = () => ({
  settings: { shop: 'My Supermarket', currency: 'GH₵', pin: '1234', wifiName: '', wifiPass: '' },
  products: [], seq: 1, cartSeq: 100, carts: {}, sales: []
});
let db;
try {
  db = Object.assign(fresh(), JSON.parse(fs.readFileSync(DATA, 'utf8')));
} catch (e) {
  if (fs.existsSync(DATA)) {
    console.error('\n  data.json could not be read. It was NOT overwritten.\n  Restore a copy from the "backups" folder, then start again.\n');
    process.exit(1);
  }
  db = fresh();
}

let saveT;
function save() { clearTimeout(saveT); saveT = setTimeout(saveNow, 150); }
function saveNow() {
  const tmp = DATA + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(db));
  fs.renameSync(tmp, DATA);
}
const localDate = (d = new Date()) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

// one backup copy per day, keep the last 30
function dailyBackup() {
  try {
    if (!fs.existsSync(DATA)) return;
    fs.mkdirSync(BACKUPS, { recursive: true });
    const file = path.join(BACKUPS, `pricecheck-${localDate()}.json`);
    if (!fs.existsSync(file)) fs.copyFileSync(DATA, file);
    const old = fs.readdirSync(BACKUPS).filter(f => f.endsWith('.json')).sort().slice(0, -30);
    old.forEach(f => fs.unlinkSync(path.join(BACKUPS, f)));
  } catch (e) { console.error('Backup failed:', e.message); }
}

/* ---------------- helpers ---------------- */
const uid = () => crypto.randomBytes(9).toString('base64url');
const round = n => Math.round(n * 100) / 100;
const str = (v, max = 120) => String(v ?? '').trim().slice(0, max);
const findProduct = id => db.products.find(p => p.id === id);

function nextCode() {
  let c;
  do { c = 'P' + String(db.seq++).padStart(5, '0'); } while (db.products.some(p => p.code === c));
  return c;
}

function cleanProduct(b, existing) {
  const name = str(b.name);
  const price = round(parseFloat(b.price));
  if (!name) throw new Error('Product name is required');
  if (!(price >= 0)) throw new Error('Price must be a number');
  const code = str(b.code, 60);
  if (code && db.products.some(p => p !== existing && p.code.toLowerCase() === code.toLowerCase()))
    throw new Error('That barcode is already used by another product');
  return {
    name, price, code: code || (existing ? existing.code : nextCode()),
    size: str(b.size, 40), category: str(b.category, 40),
    instock: b.instock !== false
  };
}

function cartView(c) {
  if (c.status === 'paid') return { id: c.id, code: c.code, name: c.name, status: 'paid', ...c.paid };
  const lines = []; let total = 0, count = 0;
  for (const [pid, qty] of Object.entries(c.items)) {
    const p = findProduct(pid);
    if (!p || qty <= 0) continue;
    const instock = p.instock !== false;
    const sub = round(p.price * qty);
    if (instock) { total += sub; count += qty; }
    lines.push({ id: pid, name: p.name, size: p.size, price: p.price, qty, sub, instock });
  }
  lines.sort((a, b) => a.name.localeCompare(b.name));
  return { id: c.id, code: c.code, name: c.name, status: c.status, created: c.created, updated: c.updated, lines, total: round(total), count };
}

function cleanItems(items) {
  const out = {};
  if (items && typeof items === 'object') {
    for (const [pid, q] of Object.entries(items)) {
      const qty = Math.min(999, Math.max(0, Math.floor(+q || 0)));
      if (qty > 0 && findProduct(pid)) out[pid] = qty;
    }
  }
  return out;
}

function newCart(name) {
  const open = Object.values(db.carts).filter(c => c.status !== 'paid');
  if (open.length >= 500) throw new Error('Too many open carts');
  const used = new Set(open.map(c => c.code));
  let code;
  do { db.cartSeq = db.cartSeq >= 999 ? 100 : db.cartSeq + 1; code = String(db.cartSeq); } while (used.has(code));
  const c = { id: uid(), code, name: str(name, 40), items: {}, status: 'shopping', created: Date.now(), updated: Date.now() };
  db.carts[c.id] = c;
  return c;
}

function payCart(c, received) {
  const v = cartView(c);
  const lines = v.lines.filter(l => l.instock).map(({ name, size, price, qty, sub }) => ({ name, size, price, qty, sub }));
  if (!lines.length) throw new Error('This cart is empty');
  const rec = received > 0 ? round(received) : null;
  const sale = {
    id: uid(), code: c.code, name: c.name, lines, total: v.total, count: v.count,
    received: rec, change: rec != null ? round(rec - v.total) : null, at: Date.now(), date: localDate()
  };
  db.sales.push(sale);
  c.status = 'paid';
  c.paid = { lines, total: sale.total, count: sale.count, received: sale.received, change: sale.change, at: sale.at };
  c.items = {}; c.updated = Date.now();
  return sale;
}

// remove finished and abandoned carts
function cleanupCarts() {
  const now = Date.now(); let changed = false;
  for (const c of Object.values(db.carts)) {
    const age = now - c.updated;
    if ((c.status === 'paid' && age > 2 * 3600e3) || (c.status !== 'paid' && age > 12 * 3600e3)) { delete db.carts[c.id]; changed = true; }
  }
  if (changed) { save(); broadcast('carts'); }
}

// network addresses phones can use, best first:
// Windows Mobile Hotspot (always 192.168.137.1), then Wi-Fi/Ethernet, and virtual adapters (WSL, VirtualBox, VMware) last
function addresses() {
  const out = [];
  for (const [name, list] of Object.entries(os.networkInterfaces()))
    for (const a of list || []) {
      if (a.family !== 'IPv4' || a.internal) continue;
      let score = 0;
      if (a.address === '192.168.137.1') score += 100;
      if (/wi-?fi|wlan|wireless/i.test(name)) score += 50;
      if (/ethernet|local area/i.test(name)) score += 20;
      if (/vethernet|virtual|vmware|vbox|wsl|hyper-v|docker|loopback|bluetooth/i.test(name) || /^192\.168\.56\./.test(a.address)) score -= 100;
      out.push({ address: a.address, name, score });
    }
  return out.sort((a, b) => b.score - a.score);
}

/* ---------------- live updates (Server-Sent Events) ---------------- */
const clients = new Set();
function broadcast(type) { for (const r of clients) r.write(`data: ${type}\n\n`); }
setInterval(() => { for (const r of clients) r.write(': ping\n\n'); }, 25000);

/* ---------------- admin login ---------------- */
const tokens = new Set();
const fails = new Map(); // ip -> {n, until}
function isAdmin(req, url) {
  const t = req.headers['x-token'] || url.searchParams.get('token');
  return t && tokens.has(t);
}

/* ---------------- http ---------------- */
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.ico': 'image/x-icon' };

function send(res, code, body, headers = {}) {
  res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...headers });
  res.end(JSON.stringify(body));
}
function readBody(req, limit = 20e6) {
  return new Promise((resolve, reject) => {
    let size = 0; const chunks = [];
    req.on('data', c => { size += c.length; if (size > limit) { reject(new Error('Request too large')); req.destroy(); } else chunks.push(c); });
    req.on('end', () => { try { resolve(chunks.length ? JSON.parse(Buffer.concat(chunks).toString('utf8')) : {}); } catch { reject(new Error('Bad request')); } });
    req.on('error', reject);
  });
}
function serveStatic(p, res) {
  const file = p === '/' ? 'shop.html' : p === '/admin' || p === '/admin/' ? 'admin.html' : p.slice(1);
  const full = path.normalize(path.join(PUB, decodeURIComponent(file)));
  if (!full.startsWith(PUB) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) {
    res.writeHead(404, { 'Content-Type': 'text/plain' }); return res.end('Not found');
  }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(full)] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
  fs.createReadStream(full).pipe(res);
}

const routes = [];
const route = (method, pattern, admin, fn) => routes.push({ method, re: new RegExp('^' + pattern.replace(/:\w+/g, '([^/]+)') + '$'), admin, fn });

/* customer routes */
route('GET', '/api/catalog', false, () => ({
  shop: db.settings.shop, currency: db.settings.currency,
  products: db.products.map(({ id, name, price, size, category, instock, code }) => ({ id, name, price, size, category, instock, code }))
}));
route('POST', '/api/carts', false, async req => {
  const b = await readBody(req, 1e4);
  const c = newCart(b.name); save(); broadcast('carts');
  return cartView(c);
});
route('GET', '/api/carts/:id', false, (req, id) => {
  const c = db.carts[id]; if (!c) throw Object.assign(new Error('Cart not found'), { code: 404 });
  return cartView(c);
});
route('PUT', '/api/carts/:id', false, async (req, id) => {
  const c = db.carts[id]; if (!c) throw Object.assign(new Error('Cart not found'), { code: 404 });
  const b = await readBody(req, 1e5);
  if (c.status === 'paid') return cartView(c);
  if (b.items) c.items = cleanItems(b.items);
  if (b.name !== undefined) c.name = str(b.name, 40);
  if (b.status === 'shopping' || b.status === 'ready') c.status = b.status;
  c.updated = Date.now(); save(); broadcast('carts');
  return cartView(c);
});

/* admin routes */
route('POST', '/api/login', false, async req => {
  const ip = req.socket.remoteAddress, f = fails.get(ip) || { n: 0, until: 0 };
  if (Date.now() < f.until) throw Object.assign(new Error('Too many wrong PINs. Wait 30 seconds.'), { code: 429 });
  const b = await readBody(req, 1e4);
  if (String(b.pin ?? '') !== String(db.settings.pin)) {
    f.n++; if (f.n >= 5) { f.n = 0; f.until = Date.now() + 30e3; } fails.set(ip, f);
    throw Object.assign(new Error('Wrong PIN'), { code: 401 });
  }
  fails.delete(ip);
  const t = uid(); tokens.add(t); return { token: t };
});
route('GET', '/api/admin/state', true, () => {
  const today = localDate(), todays = db.sales.filter(s => s.date === today);
  const { pin, ...settings } = db.settings;
  return {
    settings, products: db.products,
    carts: Object.values(db.carts).map(cartView),
    today: { count: todays.length, total: round(todays.reduce((a, s) => a + s.total, 0)) }
  };
});
route('GET', '/api/admin/info', true, () => ({ port: PORT, addresses: addresses() }));
route('GET', '/api/admin/sales', true, (req, _, url) => {
  const date = url.searchParams.get('date') || localDate();
  const list = db.sales.filter(s => s.date === date).sort((a, b) => b.at - a.at);
  return { date, sales: list, total: round(list.reduce((a, s) => a + s.total, 0)) };
});
route('POST', '/api/admin/products', true, async req => {
  const p = { id: uid(), ...cleanProduct(await readBody(req)), updated: Date.now(), printedPrice: null };
  db.products.push(p); save(); broadcast('catalog'); return p;
});
route('PUT', '/api/admin/products/:id', true, async (req, id) => {
  const p = findProduct(id); if (!p) throw Object.assign(new Error('Product not found'), { code: 404 });
  const b = await readBody(req);
  if (Object.keys(b).length === 1 && 'instock' in b) p.instock = b.instock !== false; // quick in-stock toggle
  else Object.assign(p, cleanProduct({ ...p, ...b }, p));
  p.updated = Date.now(); save(); broadcast('catalog'); broadcast('carts'); return p;
});
route('DELETE', '/api/admin/products/:id', true, (req, id) => {
  db.products = db.products.filter(p => p.id !== id);
  for (const c of Object.values(db.carts)) delete c.items[id];
  save(); broadcast('catalog'); broadcast('carts'); return { ok: true };
});
route('POST', '/api/admin/products/import', true, async req => {
  const { rows } = await readBody(req); let added = 0, updated = 0;
  for (const r of Array.isArray(rows) ? rows : []) {
    try {
      const code = str(r.code, 60);
      const ex = code ? db.products.find(p => p.code.toLowerCase() === code.toLowerCase())
        : db.products.find(p => p.name.toLowerCase() === str(r.name).toLowerCase() && p.size.toLowerCase() === str(r.size, 40).toLowerCase());
      if (ex) { Object.assign(ex, cleanProduct({ ...ex, ...r, code: code || ex.code }, ex), { updated: Date.now() }); updated++; }
      else { db.products.push({ id: uid(), ...cleanProduct(r), updated: Date.now(), printedPrice: null }); added++; }
    } catch {}
  }
  save(); broadcast('catalog'); broadcast('carts'); return { added, updated };
});
route('POST', '/api/admin/products/printed', true, async req => {
  const { ids } = await readBody(req);
  for (const p of db.products) if (ids.includes(p.id)) p.printedPrice = p.price;
  save(); return { ok: true };
});
route('PUT', '/api/admin/settings', true, async req => {
  const b = await readBody(req, 1e4), s = db.settings;
  if (b.shop !== undefined) s.shop = str(b.shop, 60) || 'My Supermarket';
  if (b.currency !== undefined) s.currency = str(b.currency, 8) || 'GH₵';
  if (b.wifiName !== undefined) s.wifiName = str(b.wifiName, 60);
  if (b.wifiPass !== undefined) s.wifiPass = str(b.wifiPass, 60);
  if (b.pin) { if (!/^\d{4,8}$/.test(b.pin)) throw new Error('PIN must be 4 to 8 digits'); s.pin = b.pin; }
  save(); broadcast('catalog'); return { ok: true };
});
route('POST', '/api/admin/carts', true, async req => {
  const c = newCart((await readBody(req, 1e4)).name || 'Counter'); save(); broadcast('carts'); return cartView(c);
});
route('PUT', '/api/admin/carts/:id', true, async (req, id) => {
  const c = db.carts[id]; if (!c || c.status === 'paid') throw Object.assign(new Error('Cart not found'), { code: 404 });
  const b = await readBody(req, 1e5);
  if (b.items) c.items = cleanItems(b.items);
  if (b.name !== undefined) c.name = str(b.name, 40);
  c.updated = Date.now(); save(); broadcast('carts'); return cartView(c);
});
route('POST', '/api/admin/carts/:id/pay', true, async (req, id) => {
  const c = db.carts[id]; if (!c || c.status === 'paid') throw Object.assign(new Error('Cart not found'), { code: 404 });
  const b = await readBody(req, 1e4);
  const sale = payCart(c, parseFloat(b.received)); save(); broadcast('carts'); return sale;
});
route('DELETE', '/api/admin/carts/:id', true, (req, id) => {
  delete db.carts[id]; save(); broadcast('carts'); return { ok: true };
});
route('GET', '/api/admin/backup', true, (req, _, url, res) => {
  res.writeHead(200, { 'Content-Type': 'application/json', 'Content-Disposition': `attachment; filename="pricecheck-backup-${localDate()}.json"` });
  res.end(JSON.stringify(db, null, 1));
});
route('POST', '/api/admin/restore', true, async req => {
  const { data } = await readBody(req);
  if (!data || !Array.isArray(data.products) || !data.settings) throw new Error('That is not a PriceCheck backup file');
  saveNow(); // keep a copy of what we are replacing
  fs.mkdirSync(BACKUPS, { recursive: true });
  fs.copyFileSync(DATA, path.join(BACKUPS, `before-restore-${Date.now()}.json`));
  db = Object.assign(fresh(), data); db.settings = Object.assign(fresh().settings, data.settings);
  save(); broadcast('catalog'); broadcast('carts'); return { products: db.products.length };
});

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://local');
  const p = url.pathname;
  try {
    if (p === '/api/events') {
      res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-store', Connection: 'keep-alive' });
      res.write('retry: 3000\n\n'); clients.add(res);
      req.on('close', () => clients.delete(res));
      return;
    }
    if (!p.startsWith('/api/')) return serveStatic(p, res);
    for (const r of routes) {
      const m = r.method === req.method && p.match(r.re);
      if (!m) continue;
      if (r.admin && !isAdmin(req, url)) return send(res, 401, { error: 'Please log in again' });
      const out = await r.fn(req, m[1], url, res);
      if (!res.headersSent) send(res, 200, out);
      return;
    }
    send(res, 404, { error: 'Not found' });
  } catch (e) {
    if (!res.headersSent) send(res, e.code || 400, { error: e.message || 'Something went wrong' });
  }
});

server.listen(PORT, '0.0.0.0', () => {
  dailyBackup(); setInterval(dailyBackup, 3600e3);
  cleanupCarts(); setInterval(cleanupCarts, 600e3);
  const addrs = addresses();
  console.log(`\n  PriceCheck is running.\n`);
  console.log(`  Owner (on this laptop):  http://localhost:${PORT}/admin`);
  if (addrs.length) {
    console.log(`  Customers (on shop Wi-Fi):`);
    addrs.forEach(a => console.log(`      http://${a.address}:${PORT}/   (${a.name})`));
  } else console.log('  No Wi-Fi network found yet. Turn on Mobile Hotspot, then restart.');
  console.log(`\n  Keep this window open while the shop is open. Close it to stop.\n`);
  if (db.settings.pin === '1234') console.log('  Owner PIN is 1234. Change it in Settings.\n');
});
server.on('error', e => {
  if (e.code === 'EADDRINUSE') console.error(`\n  Port ${PORT} is busy. PriceCheck may already be running.\n`);
  else console.error(e);
  process.exit(1);
});
process.on('SIGINT', () => { saveNow(); process.exit(0); });
