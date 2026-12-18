import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'store.dart';

typedef AssetLoader = Future<List<int>?> Function(String path);

class NetAddress {
  NetAddress(this.address, this.name, this.score);
  final String address, name;
  final int score;
  String url(int port) => 'http://$address:$port/';
  @override
  String toString() => '$address ($name)';
}

/// The shop's local web server. Runs inside the admin app (or `dart run bin/serve.dart`).
/// Customers reach it over the shop Wi-Fi / hotspot. No internet involved.
///
///   GET  /api/catalog          products and prices
///   POST /api/carts            start a cart {name}
///   GET  /api/carts/:id        a cart with current prices and total
///   PUT  /api/carts/:id        {items: {productId: qty}, name, status: shopping|ready}
///   GET  /api/events           live updates (Server-Sent Events, used by the web page)
///   GET  /api/poll?since=N     live updates by long polling (used by the customer app)
///   GET  /                     the no-install customer web page
class ShopServer {
  ShopServer(this.store, {required this.asset, this.port = 8080});

  final ShopStore store;
  final AssetLoader asset;
  final int port;
  HttpServer? _server;
  StreamSubscription<String>? _sub;
  final _sse = <HttpResponse>{};
  Timer? _ping;

  bool get running => _server != null;
  int get customersConnected => _sse.length;

  Future<void> start() async {
    if (_server != null) return;
    final s = await HttpServer.bind(InternetAddress.anyIPv4, port, shared: true);
    s.idleTimeout = const Duration(seconds: 30);
    _server = s;
    _sub = store.changes.listen(_broadcast);
    _ping = Timer.periodic(const Duration(seconds: 25), (_) => _broadcast(null));
    s.listen((r) => _handle(r).catchError((_) {}));
  }

  Future<void> stop() async {
    _ping?.cancel();
    await _sub?.cancel();
    for (final r in _sse.toList()) {
      try {
        await r.close();
      } catch (_) {}
    }
    _sse.clear();
    await _server?.close(force: true);
    _server = null;
  }

  void _broadcast(String? what) {
    for (final r in _sse.toList()) {
      try {
        r.write(what == null ? ': ping\n\n' : 'data: $what\n\n');
        r.flush().catchError((_) => _sse.remove(r));
      } catch (_) {
        _sse.remove(r);
      }
    }
  }

  /// Addresses phones can use, best first. Hotspot interfaces win; mobile data and virtual adapters lose.
  static Future<List<NetAddress>> addresses() async {
    final out = <NetAddress>[];
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in i.addresses) {
        if (a.isLoopback) continue;
        final n = i.name.toLowerCase(), ip = a.address;
        var score = 0;
        if (ip == '192.168.43.1' || ip == '192.168.137.1') score += 100; // Android / Windows hotspot defaults
        if (RegExp(r'^(ap|swlan|softap|wlan1|wigig)').hasMatch(n)) score += 80; // Android hotspot interfaces
        if (RegExp(r'wlan|wi-?fi|wireless').hasMatch(n)) score += 50;
        if (RegExp(r'eth|local area').hasMatch(n)) score += 20;
        if (RegExp(r'rmnet|ccmni|pdp|v4-|tun|vethernet|virtual|vmware|vbox|wsl|docker|bluetooth').hasMatch(n) || ip.startsWith('192.168.56.')) score -= 100;
        out.add(NetAddress(ip, i.name, score));
      }
    }
    out.sort((a, b) => b.score.compareTo(a.score));
    return out;
  }

  /* ---------------- http ---------------- */
  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Methods', 'GET, POST, PUT, OPTIONS')
      ..set('Access-Control-Allow-Headers', 'Content-Type');
    final path = req.uri.path;
    try {
      if (req.method == 'OPTIONS') {
        res.statusCode = 204;
        return await res.close();
      }
      if (path == '/api/events') return _events(req);
      if (path == '/api/poll') return await _poll(req);
      if (!path.startsWith('/api/')) return await _static(req);

      final seg = path.split('/').where((s) => s.isNotEmpty).toList(); // ['api', 'carts', id]
      Object? out;
      if (req.method == 'GET' && path == '/api/catalog') {
        out = {...store.catalog().toJson(), 'version': store.version};
      } else if (req.method == 'POST' && path == '/api/carts') {
        final b = await _body(req);
        out = store.newCart('${b['name'] ?? ''}').toJson();
      } else if (seg.length == 3 && seg[1] == 'carts' && req.method == 'GET') {
        out = store.cart(seg[2]).toJson();
      } else if (seg.length == 3 && seg[1] == 'carts' && req.method == 'PUT') {
        final b = await _body(req);
        out = store.updateCart(seg[2], items: b['items'], name: b['name'] as String?, status: b['status'] as String?).toJson();
      } else {
        throw ShopException('Not found', 404);
      }
      await _json(res, 200, out);
    } on ShopException catch (e) {
      await _json(res, e.status, {'error': e.message});
    } catch (e) {
      await _json(res, 400, {'error': 'Bad request'});
    }
  }

  Future<Map<String, dynamic>> _body(HttpRequest req) async {
    if ((req.contentLength) > 200000) throw ShopException('Request too large', 413);
    final text = await utf8.decoder.bind(req).join();
    if (text.isEmpty) return {};
    final j = jsonDecode(text);
    return j is Map<String, dynamic> ? j : {};
  }

  Future<void> _json(HttpResponse res, int code, Object? body) async {
    res
      ..statusCode = code
      ..headers.contentType = ContentType.json
      ..headers.set('Cache-Control', 'no-store')
      ..write(jsonEncode(body));
    await res.close();
  }

  void _events(HttpRequest req) {
    final res = req.response
      ..bufferOutput = false
      ..headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8')
      ..headers.set('Cache-Control', 'no-store')
      ..headers.set('Connection', 'keep-alive');
    req.response.persistentConnection = true;
    res.write('retry: 3000\n\n');
    res.flush();
    _sse.add(res);
    res.done.whenComplete(() => _sse.remove(res)).catchError((_) => null);
  }

  Future<void> _poll(HttpRequest req) async {
    final since = int.tryParse(req.uri.queryParameters['since'] ?? '') ?? -1;
    if (store.version <= since) {
      try {
        await store.changes.first.timeout(const Duration(seconds: 25));
      } catch (_) {}
    }
    await _json(req.response, 200, {'version': store.version});
  }

  static const _types = {
    'html': 'text/html; charset=utf-8', 'css': 'text/css; charset=utf-8', 'js': 'text/javascript; charset=utf-8',
    'json': 'application/json', 'png': 'image/png', 'svg': 'image/svg+xml', 'ico': 'image/x-icon',
  };

  Future<void> _static(HttpRequest req) async {
    var p = req.uri.path == '/' ? 'shop.html' : req.uri.path.substring(1);
    if (p.contains('..')) p = '';
    final bytes = p.isEmpty ? null : await asset(p);
    final res = req.response;
    if (bytes == null) {
      res.statusCode = 404;
      res.write('Not found');
      return res.close();
    }
    res.headers.set('Content-Type', _types[p.split('.').last] ?? 'application/octet-stream');
    res.headers.set('Cache-Control', 'no-cache');
    res.add(bytes);
    await res.close();
  }
}
