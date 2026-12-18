import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'models.dart';

class ShopException implements Exception {
  ShopException(this.message, [this.status = 400]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// A cart as stored: just product ids and quantities. Prices come from the products.
class _Cart {
  _Cart({required this.id, required this.code, required this.name, Map<String, int>? items, this.status = 'shopping', int? created, int? updated, this.paid})
      : items = items ?? {},
        created = created ?? DateTime.now().millisecondsSinceEpoch,
        updated = updated ?? DateTime.now().millisecondsSinceEpoch;
  final String id, code;
  String name;
  Map<String, int> items;
  String status;
  int created, updated;
  Map<String, dynamic>? paid;

  factory _Cart.fromJson(Map<String, dynamic> j) => _Cart(
        id: '${j['id']}', code: '${j['code']}', name: '${j['name'] ?? ''}',
        items: {for (final e in Map<String, dynamic>.from(j['items'] as Map? ?? {}).entries) e.key: (e.value as num).toInt()},
        status: '${j['status'] ?? 'shopping'}',
        created: (j['created'] as num?)?.toInt(), updated: (j['updated'] as num?)?.toInt(),
        paid: j['paid'] == null ? null : Map<String, dynamic>.from(j['paid'] as Map),
      );
  Map<String, dynamic> toJson() => {'id': id, 'code': code, 'name': name, 'items': items, 'status': status, 'created': created, 'updated': updated, 'paid': paid};
}

/// All the shop's data and rules. One instance lives in the admin app.
/// Every change is saved to [file] and announced on [changes] ('catalog' or 'carts').
class ShopStore {
  ShopStore._(this.file, this.backupDir);

  final File file;
  final Directory? backupDir;

  ShopSettings settings = ShopSettings();
  List<Product> products = [];
  final Map<String, _Cart> _carts = {};
  List<Sale> sales = [];
  int _seq = 1, _cartSeq = 100;

  /// Goes up on every change. The server uses it for long polling.
  int version = 0;
  final _changes = StreamController<String>.broadcast();
  Stream<String> get changes => _changes.stream;

  Timer? _saveTimer, _maintTimer;
  final _rand = Random.secure();

  static Future<ShopStore> open(String path, {String? backupPath}) async {
    final s = ShopStore._(File(path), backupPath == null ? null : Directory(backupPath));
    if (await s.file.exists()) {
      final text = await s.file.readAsString();
      try {
        s._load(jsonDecode(text) as Map<String, dynamic>);
      } catch (_) {
        // never overwrite a file we could not read: keep a copy and start empty
        await s.file.copy('$path.damaged-${DateTime.now().millisecondsSinceEpoch}');
      }
    }
    s._dailyBackup();
    s._cleanupCarts();
    s._maintTimer = Timer.periodic(const Duration(minutes: 10), (_) {
      s._cleanupCarts();
      s._dailyBackup();
    });
    return s;
  }

  void _load(Map<String, dynamic> j) {
    settings = ShopSettings.fromJson(Map<String, dynamic>.from(j['settings'] as Map? ?? {}));
    products = [for (final p in (j['products'] as List? ?? const [])) Product.fromJson(Map<String, dynamic>.from(p as Map))];
    _carts
      ..clear()
      ..addAll({for (final c in (j['carts'] as Map? ?? {}).values) '${(c as Map)['id']}': _Cart.fromJson(Map<String, dynamic>.from(c))});
    sales = [for (final s in (j['sales'] as List? ?? const [])) Sale.fromJson(Map<String, dynamic>.from(s as Map))];
    _seq = (j['seq'] as num?)?.toInt() ?? 1;
    _cartSeq = (j['cartSeq'] as num?)?.toInt() ?? 100;
  }

  Map<String, dynamic> toJson() => {
        'settings': settings.toJson(),
        'products': [for (final p in products) p.toJson()],
        'carts': {for (final c in _carts.values) c.id: c.toJson()},
        'sales': [for (final s in sales) s.toJson()],
        'seq': _seq,
        'cartSeq': _cartSeq,
      };

  /* ---------- saving ---------- */
  void _changed(String what) {
    version++;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), saveNow);
    _changes.add(what);
  }

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(toJson()), flush: true);
    await tmp.rename(file.path);
  }

  void _dailyBackup() {
    final dir = backupDir;
    if (dir == null || !file.existsSync()) return;
    try {
      dir.createSync(recursive: true);
      final f = File('${dir.path}${Platform.pathSeparator}pricecheck-${localDate()}.json');
      if (!f.existsSync()) file.copySync(f.path);
      final old = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      if (old.length > 30) {
        for (final f in old.take(old.length - 30)) {
          f.deleteSync();
        }
      }
    } catch (_) {}
  }

  Future<void> close() async {
    _maintTimer?.cancel();
    await saveNow();
    await _changes.close();
  }

  /* ---------- helpers ---------- */
  String _uid() => base64Url.encode(List<int>.generate(9, (_) => _rand.nextInt(256)));
  Product? product(String id) => products.where((p) => p.id == id).firstOrNull;
  Product? productByCode(String code) {
    final c = code.trim().toLowerCase();
    return c.isEmpty ? null : products.where((p) => p.code.toLowerCase() == c).firstOrNull;
  }

  String _nextCode() {
    String c;
    do {
      c = 'P${(_seq++).toString().padLeft(5, '0')}';
    } while (products.any((p) => p.code == c));
    return c;
  }

  static String _clip(Object? v, [int max = 120]) {
    final s = (v ?? '').toString().trim();
    return s.length > max ? s.substring(0, max) : s;
  }

  /* ---------- products ---------- */
  Product _validate(Map<String, dynamic> b, {Product? existing}) {
    final name = _clip(b['name']);
    final price = b['price'] is num ? (b['price'] as num).toDouble() : double.tryParse('${b['price']}'.replaceAll(RegExp(r'[^\d.]'), ''));
    if (name.isEmpty) throw ShopException('Product name is required');
    if (price == null || price < 0) throw ShopException('Price must be a number');
    final code = _clip(b['code'], 60);
    if (code.isNotEmpty && products.any((p) => p != existing && p.code.toLowerCase() == code.toLowerCase())) {
      throw ShopException('That barcode is already used by another product');
    }
    return Product(
      id: existing?.id ?? _uid(),
      code: code.isNotEmpty ? code : (existing?.code ?? _nextCode()),
      name: name,
      price: round2(price),
      size: _clip(b['size'], 40),
      category: _clip(b['category'], 40),
      instock: b['instock'] != false,
      printedPrice: existing?.printedPrice,
    );
  }

  Product addProduct(Map<String, dynamic> data) {
    final p = _validate(data);
    products.add(p);
    _changed('catalog');
    return p;
  }

  Product updateProduct(String id, Map<String, dynamic> data) {
    final p = product(id) ?? (throw ShopException('Product not found', 404));
    final v = _validate({...p.toJson(), ...data}, existing: p);
    p
      ..code = v.code
      ..name = v.name
      ..price = v.price
      ..size = v.size
      ..category = v.category
      ..instock = v.instock
      ..updated = DateTime.now().millisecondsSinceEpoch;
    _changed('catalog');
    return p;
  }

  void setInStock(String id, bool instock) {
    final p = product(id) ?? (throw ShopException('Product not found', 404));
    p
      ..instock = instock
      ..updated = DateTime.now().millisecondsSinceEpoch;
    _changed('catalog');
  }

  void deleteProduct(String id) {
    products.removeWhere((p) => p.id == id);
    for (final c in _carts.values) {
      c.items.remove(id);
    }
    _changed('catalog');
  }

  /// Adds new products and updates existing ones (matched by barcode, or by name + size).
  ({int added, int updated}) importRows(List<Map<String, dynamic>> rows) {
    var added = 0, updated = 0;
    for (final r in rows) {
      try {
        final code = _clip(r['code'], 60).toLowerCase();
        final name = _clip(r['name']).toLowerCase(), size = _clip(r['size'], 40).toLowerCase();
        final ex = code.isNotEmpty
            ? products.where((p) => p.code.toLowerCase() == code).firstOrNull
            : products.where((p) => p.name.toLowerCase() == name && p.size.toLowerCase() == size).firstOrNull;
        if (ex != null) {
          final v = _validate({...ex.toJson(), ...r..removeWhere((k, v) => v == null), if (code.isEmpty) 'code': ex.code}, existing: ex);
          ex
            ..name = v.name
            ..price = v.price
            ..size = v.size
            ..category = v.category
            ..instock = v.instock
            ..code = v.code
            ..updated = DateTime.now().millisecondsSinceEpoch;
          updated++;
        } else {
          products.add(_validate(r));
          added++;
        }
      } catch (_) {}
    }
    _changed('catalog');
    return (added: added, updated: updated);
  }

  void markPrinted(Iterable<String> ids) {
    final set = ids.toSet();
    for (final p in products) {
      if (set.contains(p.id)) p.printedPrice = p.price;
    }
    _changed('labels');
  }

  void loadSamples() {
    const rows = [
      ['Long Grain Rice', 185, '5kg', 'Grains'], ['Sugar', 22, '1kg', 'Baking'], ['Vegetable Oil', 48.5, '1L', 'Cooking'],
      ['Tomato Paste', 14, '400g', 'Cooking'], ['Evaporated Milk', 11.5, '160g', 'Dairy'], ['Sliced Bread', 25, 'loaf', 'Bakery'],
      ['Eggs', 95, 'crate of 30', 'Dairy'], ['Bottled Water', 6, '1.5L', 'Drinks'], ['Spaghetti', 16, '500g', 'Grains'],
      ['Bar Soap', 9.5, 'each', 'Household'], ['Chocolate Drink Powder', 72, '400g', 'Drinks'], ['Toilet Roll', 42, 'pack of 4', 'Household'],
    ];
    importRows([for (final r in rows) {'name': r[0], 'price': r[1], 'size': r[2], 'category': r[3]}]);
  }

  void updateSettings({String? shop, String? currency, String? wifiName, String? wifiPass, String? pin}) {
    if (shop != null) settings.shop = _clip(shop, 60).isEmpty ? 'My Supermarket' : _clip(shop, 60);
    if (currency != null) settings.currency = _clip(currency, 8).isEmpty ? 'GH₵' : _clip(currency, 8);
    if (wifiName != null) settings.wifiName = _clip(wifiName, 60);
    if (wifiPass != null) settings.wifiPass = _clip(wifiPass, 60);
    if (pin != null) {
      if (pin.isNotEmpty && !RegExp(r'^\d{4,8}$').hasMatch(pin)) throw ShopException('PIN must be 4 to 8 digits');
      settings.pin = pin;
    }
    _changed('catalog');
  }

  Catalog catalog() => Catalog(shop: settings.shop, currency: settings.currency, products: products);

  /* ---------- carts ---------- */
  CartView _view(_Cart c) {
    if (c.status == 'paid' && c.paid != null) {
      return CartView.fromJson({'id': c.id, 'code': c.code, 'name': c.name, 'status': 'paid', ...c.paid!});
    }
    final lines = <CartLine>[];
    var total = 0.0, count = 0;
    c.items.forEach((pid, qty) {
      final p = product(pid);
      if (p == null || qty <= 0) return;
      final sub = round2(p.price * qty);
      if (p.instock) {
        total += sub;
        count += qty;
      }
      lines.add(CartLine(id: pid, name: p.name, size: p.size, price: p.price, qty: qty, sub: sub, instock: p.instock));
    });
    lines.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return CartView(id: c.id, code: c.code, name: c.name, status: c.status, lines: lines, total: round2(total), count: count, created: c.created, updated: c.updated);
  }

  List<CartView> openCarts() => [for (final c in _carts.values) if (c.status != 'paid') _view(c)];
  CartView cart(String id) => _view(_carts[id] ?? (throw ShopException('Cart not found', 404)));

  Map<String, int> _cleanItems(Object? items) {
    final out = <String, int>{};
    if (items is Map) {
      items.forEach((k, v) {
        final q = (v is num ? v.toInt() : int.tryParse('$v') ?? 0).clamp(0, 999);
        if (q > 0 && product('$k') != null) out['$k'] = q;
      });
    }
    return out;
  }

  CartView newCart(String name) {
    final open = _carts.values.where((c) => c.status != 'paid').toList();
    if (open.length >= 500) throw ShopException('Too many open carts');
    final used = open.map((c) => c.code).toSet();
    String code;
    do {
      _cartSeq = _cartSeq >= 999 ? 100 : _cartSeq + 1;
      code = '$_cartSeq';
    } while (used.contains(code));
    final c = _Cart(id: _uid(), code: code, name: _clip(name, 40));
    _carts[c.id] = c;
    _changed('carts');
    return _view(c);
  }

  /// Customer changes: items, name, and shopping/ready. Ignored once paid.
  CartView updateCart(String id, {Object? items, String? name, String? status}) {
    final c = _carts[id] ?? (throw ShopException('Cart not found', 404));
    if (c.status == 'paid') return _view(c);
    if (items != null) c.items = _cleanItems(items);
    if (name != null) c.name = _clip(name, 40);
    if (status == 'shopping' || status == 'ready') c.status = status!;
    c.updated = DateTime.now().millisecondsSinceEpoch;
    _changed('carts');
    return _view(c);
  }

  CartView setCartQty(String id, String productId, int qty) {
    final c = _carts[id] ?? (throw ShopException('Cart not found', 404));
    if (c.status == 'paid') throw ShopException('This cart is already paid');
    final items = Map<String, int>.from(c.items);
    if (qty > 0) {
      items[productId] = qty;
    } else {
      items.remove(productId);
    }
    return updateCart(id, items: items);
  }

  Sale payCart(String id, {double? received}) {
    final c = _carts[id] ?? (throw ShopException('Cart not found', 404));
    if (c.status == 'paid') throw ShopException('This cart is already paid');
    final v = _view(c);
    final lines = v.lines.where((l) => l.instock).toList();
    if (lines.isEmpty) throw ShopException('This cart is empty');
    final rec = received != null && received > 0 ? round2(received) : null;
    if (rec != null && rec < v.total) throw ShopException('Cash received is less than the total');
    final now = DateTime.now().millisecondsSinceEpoch;
    final sale = Sale(
      id: _uid(), code: c.code, name: c.name, lines: lines, total: v.total, count: v.count,
      at: now, date: localDate(), received: rec, change: rec == null ? null : round2(rec - v.total),
    );
    sales.add(sale);
    c
      ..status = 'paid'
      ..items = {}
      ..updated = now
      ..paid = {'lines': [for (final l in lines) l.toJson()], 'total': sale.total, 'count': sale.count, 'received': sale.received, 'change': sale.change, 'at': now};
    _changed('carts');
    return sale;
  }

  void deleteCart(String id) {
    _carts.remove(id);
    _changed('carts');
  }

  /// Paid carts are kept 2 hours (so the customer sees the receipt); unfinished ones 12 hours.
  void _cleanupCarts() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final before = _carts.length;
    _carts.removeWhere((_, c) => now - c.updated > (c.status == 'paid' ? 2 : 12) * 3600 * 1000);
    if (_carts.length != before) _changed('carts');
  }

  /* ---------- sales ---------- */
  List<Sale> salesOn(String date) => sales.where((s) => s.date == date).toList()..sort((a, b) => b.at.compareTo(a.at));
  ({int count, double total}) daySummary([String? date]) {
    final list = salesOn(date ?? localDate());
    return (count: list.length, total: round2(list.fold(0.0, (a, s) => a + s.total)));
  }

  /* ---------- backup ---------- */
  String backupJson() => const JsonEncoder.withIndent(' ').convert(toJson());

  Future<int> restore(String json) async {
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(json) as Map<String, dynamic>;
      if (data['products'] is! List || data['settings'] is! Map) throw const FormatException();
    } catch (_) {
      throw ShopException('That is not a PriceCheck backup file');
    }
    await saveNow();
    if (backupDir != null) {
      backupDir!.createSync(recursive: true);
      await file.copy('${backupDir!.path}${Platform.pathSeparator}before-restore-${DateTime.now().millisecondsSinceEpoch}.json');
    }
    _load(data);
    _changed('catalog');
    _changed('carts');
    return products.length;
  }
}
