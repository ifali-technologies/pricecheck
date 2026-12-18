// Data shared by the admin app, the customer app and the shop server.
// This file has no dart:io import, so the customer app can use it on the web too.

double round2(num n) => (n * 100).roundToDouble() / 100;

/// "GH₵ 1,234.50"
String formatMoney(String currency, num amount) {
  final neg = amount < 0;
  final fixed = round2(amount.abs()).toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${neg ? '-' : ''}$currency $whole.${parts[1]}';
}

String localDate([DateTime? d]) {
  d ??= DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
String _str(Object? v) => v == null ? '' : '$v';

class Product {
  Product({
    required this.id,
    required this.code,
    required this.name,
    required this.price,
    this.size = '',
    this.category = '',
    this.instock = true,
    this.printedPrice,
    int? updated,
  }) : updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  String code;
  String name;
  double price;
  String size;
  String category;
  bool instock;
  double? printedPrice;
  int updated;

  bool get needsLabel => printedPrice != price;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: _str(j['id']),
        code: _str(j['code']),
        name: _str(j['name']),
        price: _num(j['price']),
        size: _str(j['size']),
        category: _str(j['category']),
        instock: j['instock'] != false,
        printedPrice: j['printedPrice'] == null ? null : _num(j['printedPrice']),
        updated: (j['updated'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'code': code, 'name': name, 'price': price, 'size': size,
        'category': category, 'instock': instock, 'printedPrice': printedPrice, 'updated': updated,
      };

  /// What customers are allowed to see.
  Map<String, dynamic> toPublicJson() => {
        'id': id, 'code': code, 'name': name, 'price': price, 'size': size,
        'category': category, 'instock': instock,
      };
}

class CartLine {
  CartLine({required this.id, required this.name, required this.size, required this.price, required this.qty, required this.sub, this.instock = true});
  final String id, name, size;
  final double price, sub;
  final int qty;
  final bool instock;

  factory CartLine.fromJson(Map<String, dynamic> j) => CartLine(
        id: _str(j['id']), name: _str(j['name']), size: _str(j['size']),
        price: _num(j['price']), qty: (j['qty'] as num?)?.toInt() ?? 0, sub: _num(j['sub']),
        instock: j['instock'] != false,
      );
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'size': size, 'price': price, 'qty': qty, 'sub': sub, 'instock': instock};
}

/// A cart as customers and the counter see it: lines priced with the shop's current prices.
class CartView {
  CartView({
    required this.id,
    required this.code,
    required this.name,
    required this.status,
    required this.lines,
    required this.total,
    required this.count,
    this.created = 0,
    this.updated = 0,
    this.received,
    this.change,
    this.paidAt,
  });
  final String id, code, name;
  final String status; // shopping | ready | paid
  final List<CartLine> lines;
  final double total;
  final int count, created, updated;
  final double? received, change;
  final int? paidAt;

  bool get isPaid => status == 'paid';
  bool get isReady => status == 'ready';

  factory CartView.fromJson(Map<String, dynamic> j) => CartView(
        id: _str(j['id']), code: _str(j['code']), name: _str(j['name']), status: _str(j['status']),
        lines: [for (final l in (j['lines'] as List? ?? const [])) CartLine.fromJson(Map<String, dynamic>.from(l as Map))],
        total: _num(j['total']), count: (j['count'] as num?)?.toInt() ?? 0,
        created: (j['created'] as num?)?.toInt() ?? 0, updated: (j['updated'] as num?)?.toInt() ?? 0,
        received: j['received'] == null ? null : _num(j['received']),
        change: j['change'] == null ? null : _num(j['change']),
        paidAt: (j['at'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'code': code, 'name': name, 'status': status,
        'lines': [for (final l in lines) l.toJson()],
        'total': total, 'count': count, 'created': created, 'updated': updated,
        if (received != null) 'received': received,
        if (change != null) 'change': change,
        if (paidAt != null) 'at': paidAt,
      };
}

class Sale {
  Sale({required this.id, required this.code, required this.name, required this.lines, required this.total, required this.count, required this.at, required this.date, this.received, this.change});
  final String id, code, name, date;
  final List<CartLine> lines;
  final double total;
  final int count, at;
  final double? received, change;

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        id: _str(j['id']), code: _str(j['code']), name: _str(j['name']),
        lines: [for (final l in (j['lines'] as List? ?? const [])) CartLine.fromJson(Map<String, dynamic>.from(l as Map))],
        total: _num(j['total']), count: (j['count'] as num?)?.toInt() ?? 0,
        at: (j['at'] as num?)?.toInt() ?? 0, date: _str(j['date']),
        received: j['received'] == null ? null : _num(j['received']),
        change: j['change'] == null ? null : _num(j['change']),
      );
  Map<String, dynamic> toJson() => {
        'id': id, 'code': code, 'name': name, 'lines': [for (final l in lines) l.toJson()],
        'total': total, 'count': count, 'at': at, 'date': date, 'received': received, 'change': change,
      };
}

class ShopSettings {
  ShopSettings({this.shop = 'My Supermarket', this.currency = 'GH₵', this.wifiName = '', this.wifiPass = '', this.pin = ''});
  String shop, currency, wifiName, wifiPass;
  /// Optional PIN that locks the admin app. Empty = no lock.
  String pin;

  factory ShopSettings.fromJson(Map<String, dynamic> j) => ShopSettings(
        shop: _str(j['shop']).isEmpty ? 'My Supermarket' : _str(j['shop']),
        currency: _str(j['currency']).isEmpty ? 'GH₵' : _str(j['currency']),
        wifiName: _str(j['wifiName']), wifiPass: _str(j['wifiPass']), pin: _str(j['pin']),
      );
  Map<String, dynamic> toJson() => {'shop': shop, 'currency': currency, 'wifiName': wifiName, 'wifiPass': wifiPass, 'pin': pin};
}

/// What GET /api/catalog returns.
class Catalog {
  Catalog({required this.shop, required this.currency, required this.products});
  final String shop, currency;
  final List<Product> products;

  factory Catalog.fromJson(Map<String, dynamic> j) => Catalog(
        shop: _str(j['shop']), currency: _str(j['currency']).isEmpty ? 'GH₵' : _str(j['currency']),
        products: [for (final p in (j['products'] as List? ?? const [])) Product.fromJson(Map<String, dynamic>.from(p as Map))],
      );
  Map<String, dynamic> toJson() => {'shop': shop, 'currency': currency, 'products': [for (final p in products) p.toPublicJson()]};
}

/// Simple word search over name, size, category and barcode.
List<Product> searchProducts(Iterable<Product> list, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  return list.where((p) {
    final hay = '${p.name} ${p.size} ${p.category} ${p.code}'.toLowerCase();
    return words.every(hay.contains);
  }).toList();
}
