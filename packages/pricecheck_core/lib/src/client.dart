import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class ShopApiException implements Exception {
  ShopApiException(this.message, [this.status = 0]);
  final String message;
  /// HTTP status; 0 means the shop could not be reached.
  final int status;
  bool get offline => status == 0;
  @override
  String toString() => message;
}

/// Talks to the shop server from the customer app. Works on Android and on the web.
class ShopClient {
  ShopClient(String baseUrl, {http.Client? client})
      : baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl,
        _http = client ?? http.Client();

  final String baseUrl;
  final http.Client _http;

  /// Normalises what a person types or a QR code holds: "192.168.43.1" -> "http://192.168.43.1:8080".
  static String normalize(String input) {
    var s = input.trim();
    if (s.isEmpty) return s;
    if (!s.startsWith('http://') && !s.startsWith('https://')) s = 'http://$s';
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty) return s;
    return Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : 8080).toString();
  }

  Future<dynamic> _send(String method, String path, [Object? body, Duration timeout = const Duration(seconds: 8)]) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    http.Response r;
    try {
      r = await http.Response.fromStream(await _http.send(req).timeout(timeout));
    } catch (_) {
      throw ShopApiException("Can't reach the shop. Make sure you're on the shop Wi-Fi.");
    }
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      data = null;
    }
    if (r.statusCode >= 400) {
      throw ShopApiException(data is Map && data['error'] != null ? '${data['error']}' : 'Something went wrong', r.statusCode);
    }
    return data;
  }

  Future<(Catalog, int)> catalog() async {
    final j = Map<String, dynamic>.from(await _send('GET', '/api/catalog') as Map);
    return (Catalog.fromJson(j), (j['version'] as num?)?.toInt() ?? 0);
  }

  Future<CartView> createCart(String name) async => CartView.fromJson(Map<String, dynamic>.from(await _send('POST', '/api/carts', {'name': name}) as Map));
  Future<CartView> getCart(String id) async => CartView.fromJson(Map<String, dynamic>.from(await _send('GET', '/api/carts/$id') as Map));
  Future<CartView> updateCart(String id, {Map<String, int>? items, String? name, String? status}) async => CartView.fromJson(Map<String, dynamic>.from(
      await _send('PUT', '/api/carts/$id', {'items': ?items, 'name': ?name, 'status': ?status}) as Map));

  /// Waits (up to ~25 s) until something changes in the shop, then returns the new version.
  Future<int> poll(int since) async {
    final j = await _send('GET', '/api/poll?since=$since', null, const Duration(seconds: 35));
    return ((j as Map)['version'] as num?)?.toInt() ?? since;
  }

  /// Returns the shop name if a PriceCheck shop answers at [url] quickly, else null.
  static Future<String?> probe(String url, {Duration timeout = const Duration(seconds: 2)}) async {
    final c = http.Client();
    try {
      final r = await c.get(Uri.parse('${normalize(url)}/api/catalog')).timeout(timeout);
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map && j['products'] is List ? '${j['shop']}' : null;
    } catch (_) {
      return null;
    } finally {
      c.close();
    }
  }

  void close() => _http.close();
}
