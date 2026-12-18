import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:pricecheck_core/pricecheck_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Stage { finding, notFound, start, shopping, ready, paid }

/// Everything the customer app knows: which shop, the price list, and this customer's cart.
/// The cart lives on the phone first, then syncs to the shop, so a dropped connection loses nothing.
class ShopSession extends ChangeNotifier {
  ShopSession(this._prefs);
  final SharedPreferences _prefs;

  Stage stage = Stage.finding;
  String? baseUrl;
  ShopClient? _client;
  Catalog? catalog;
  CartView? cart;
  Map<String, int> items = {};
  String name = '';
  bool offline = false;
  String? message;

  int _version = -1;
  bool _dirty = false;
  Timer? _syncTimer;
  int _loopId = 0;

  /* ---------- saved state ---------- */
  void _save() {
    _prefs.setString('baseUrl', baseUrl ?? '');
    _prefs.setString('cart', cart == null ? '' : jsonEncode(cart!.toJson()));
    _prefs.setString('items', jsonEncode(items));
    _prefs.setString('name', name);
    if (catalog != null) _prefs.setString('catalog', jsonEncode(catalog!.toJson()));
  }

  Future<void> init() async {
    name = _prefs.getString('name') ?? '';
    try {
      final c = _prefs.getString('catalog');
      if (c != null && c.isNotEmpty) catalog = Catalog.fromJson(jsonDecode(c) as Map<String, dynamic>);
      final k = _prefs.getString('cart');
      if (k != null && k.isNotEmpty) cart = CartView.fromJson(jsonDecode(k) as Map<String, dynamic>);
      final i = _prefs.getString('items');
      if (i != null && i.isNotEmpty) items = Map<String, int>.from((jsonDecode(i) as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
    } catch (_) {}
    await findShop();
  }

  /* ---------- finding the shop ---------- */
  Future<void> findShop() async {
    stage = Stage.finding;
    message = null;
    notifyListeners();
    final candidates = <String>{
      if ((_prefs.getString('baseUrl') ?? '').isNotEmpty) _prefs.getString('baseUrl')!,
      if (kIsWeb && Uri.base.scheme.startsWith('http')) Uri.base.origin, // web page served by the shop itself
    };
    if (!kIsWeb) {
      // when you join the owner's hotspot, the owner's phone is the Wi-Fi gateway
      try {
        final gw = await NetworkInfo().getWifiGatewayIP();
        if (gw != null && gw.isNotEmpty && gw != '0.0.0.0') candidates.add(ShopClient.normalize(gw));
      } catch (_) {}
    }
    // usual hotspot addresses (Android, Windows, iPhone)
    candidates.addAll(['192.168.43.1', '192.168.137.1', '192.168.49.1', '172.20.10.1'].map(ShopClient.normalize));

    final found = Completer<String?>();
    var pending = candidates.length;
    for (final url in candidates) {
      ShopClient.probe(url).then((shop) {
        pending--;
        if (shop != null && !found.isCompleted) found.complete(url);
        if (pending == 0 && !found.isCompleted) found.complete(null);
      });
    }
    final url = await found.future;
    if (url == null) {
      stage = Stage.notFound;
      notifyListeners();
      return;
    }
    await connect(url);
  }

  /// Connect to a shop at [input] (typed, or from the poster QR code).
  Future<bool> connect(String input) async {
    final url = ShopClient.normalize(input);
    if (url != baseUrl || _client == null) {
      // a different shop than last time: forget the old cart
      final saved = _prefs.getString('baseUrl') ?? '';
      if (saved.isNotEmpty && saved != url) {
        cart = null;
        items = {};
      }
      _client?.close();
      _client = ShopClient(url);
      baseUrl = url;
    }
    try {
      await _loadCatalog();
    } on ShopApiException catch (e) {
      message = e.message;
      stage = Stage.notFound;
      notifyListeners();
      return false;
    }
    offline = false;
    _save();
    if (cart == null) {
      stage = Stage.start;
    } else {
      await _refreshCart();
      _stageFromCart();
      if (_dirty || (cart != null && !cart!.isPaid)) await _sync();
    }
    notifyListeners();
    _listen();
    return true;
  }

  Future<void> changeShop() async {
    _loopId++;
    _client?.close();
    _client = null;
    baseUrl = null;
    cart = null;
    items = {};
    catalog = null;
    await _prefs.remove('baseUrl');
    _save();
    stage = Stage.notFound;
    notifyListeners();
  }

  /* ---------- prices and totals ---------- */
  String money(num n) => formatMoney(catalog?.currency ?? 'GH₵', n);
  Product? product(String id) => catalog?.products.where((p) => p.id == id).firstOrNull;

  List<CartLine> get lines {
    final out = <CartLine>[];
    items.forEach((id, qty) {
      final p = product(id);
      if (p != null) out.add(CartLine(id: id, name: p.name, size: p.size, price: p.price, qty: qty, sub: round2(p.price * qty), instock: p.instock));
    });
    return out..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  ({double total, int count}) get totals {
    var total = 0.0, count = 0;
    for (final l in lines) {
      if (l.instock) {
        total += l.sub;
        count += l.qty;
      }
    }
    return (total: round2(total), count: count);
  }

  /* ---------- cart ---------- */
  bool _starting = false;

  Future<void> startCart(String customerName) async {
    if (_starting) return; // a double tap must not open two carts
    _starting = true;
    name = customerName.trim();
    try {
      final old = cart;
      if (old != null && !old.isPaid && old.lines.isEmpty) {
        // reuse the empty cart we already have instead of opening another
        try {
          cart = await _client!.updateCart(old.id, name: name, status: 'shopping');
        } on ShopApiException catch (e) {
          if (e.status != 404) rethrow;
          cart = await _client!.createCart(name);
        }
      } else {
        cart = await _client!.createCart(name);
      }
      items = {};
      stage = Stage.shopping;
      _save();
    } on ShopApiException catch (e) {
      _setOffline(e);
      rethrow;
    } finally {
      _starting = false;
    }
    notifyListeners();
  }

  void setQty(String productId, int qty) {
    if (cart == null || cart!.isPaid) return;
    final p = product(productId);
    if (qty > 0 && p != null && !p.instock) return;
    if (qty > 0) {
      items[productId] = qty.clamp(1, 999);
    } else {
      items.remove(productId);
    }
    _dirty = true;
    _save();
    notifyListeners();
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 350), _sync);
  }

  int qtyOf(String productId) => items[productId] ?? 0;

  Future<void> readyToPay() => _sync(status: 'ready');
  Future<void> keepShopping() => _sync(status: 'shopping');

  void newCart() {
    cart = null;
    items = {};
    stage = Stage.start;
    _save();
    notifyListeners();
  }

  Future<void> _sync({String? status}) async {
    final c = cart, client = _client;
    if (c == null || client == null) return;
    _syncTimer?.cancel();
    final sent = jsonEncode(items);
    try {
      cart = await client.updateCart(c.id, items: Map.of(items), status: status);
      if (jsonEncode(items) == sent) _dirty = false;
      offline = false;
      _afterServer();
    } on ShopApiException catch (e) {
      if (e.status == 404) return _recreate();
      _setOffline(e);
      _syncTimer = Timer(const Duration(seconds: 4), () => _sync(status: status));
    }
  }

  /// The shop no longer has our cart: the cashier cancelled it, or it was left open overnight.
  /// Only a customer still shopping with items gets a new cart with the same items; anyone
  /// else goes back to the start, so a cancelled or empty cart never comes back by itself.
  Future<void> _recreate() async {
    if (items.isEmpty || stage != Stage.shopping) {
      newCart();
      return;
    }
    try {
      cart = await _client!.createCart(name);
      if (items.isNotEmpty) await _sync();
      _save();
      notifyListeners();
    } on ShopApiException catch (e) {
      _setOffline(e);
    }
  }

  void _afterServer() {
    final c = cart!;
    if (c.isPaid) {
      items = {};
    } else if (!_dirty) {
      // take the cashier's changes, if any
      items = {for (final l in c.lines) l.id: l.qty};
    }
    _stageFromCart();
    _save();
    notifyListeners();
  }

  void _stageFromCart() {
    final c = cart;
    if (c == null) {
      stage = Stage.start;
    } else if (c.isPaid) {
      stage = Stage.paid;
    } else if (c.isReady) {
      stage = Stage.ready;
    } else {
      stage = Stage.shopping;
    }
  }

  Future<void> _refreshCart() async {
    final c = cart, client = _client;
    if (c == null || client == null || _dirty) return;
    try {
      cart = await client.getCart(c.id);
      _afterServer();
    } on ShopApiException catch (e) {
      if (e.status == 404 && !c.isPaid) {
        await _recreate();
      } else if (e.offline) {
        _setOffline(e);
      }
    }
  }

  Future<void> _loadCatalog() async {
    final (cat, v) = await _client!.catalog();
    catalog = cat;
    _version = v;
    _save();
    notifyListeners();
  }

  void _setOffline(ShopApiException e) {
    if (!e.offline) return;
    offline = true;
    notifyListeners();
  }

  /// Waits for changes in the shop (prices, stock, the cashier taking payment) and refreshes.
  void _listen() {
    final id = ++_loopId;
    () async {
      while (id == _loopId && _client != null) {
        try {
          final v = await _client!.poll(_version);
          if (id != _loopId) return;
          final wasOffline = offline;
          offline = false;
          if (v != _version || wasOffline) {
            await _loadCatalog();
            await _refreshCart();
            if (_dirty) await _sync();
          }
          if (wasOffline) notifyListeners();
        } on ShopApiException catch (e) {
          _setOffline(e);
          await Future<void>.delayed(const Duration(seconds: 3));
        }
      }
    }();
  }

  @override
  void dispose() {
    _loopId++;
    _syncTimer?.cancel();
    _client?.close();
    super.dispose();
  }
}
