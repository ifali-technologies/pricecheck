import 'dart:io';

import 'package:pricecheck_core/pricecheck_core.dart';
import 'package:pricecheck_core/server.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late ShopStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pricecheck_test');
    store = await ShopStore.open('${dir.path}/data.json', backupPath: '${dir.path}/backups');
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  test('money formatting', () {
    expect(formatMoney('GH₵', 1234.5), 'GH₵ 1,234.50');
    expect(formatMoney('GH₵', 6), 'GH₵ 6.00');
    expect(formatMoney('GH₵', -5), '-GH₵ 5.00');
  });

  test('products: validation, barcodes and import', () {
    final p = store.addProduct({'name': 'Sugar', 'price': '22', 'size': '1kg'});
    expect(p.code, 'P00001');
    expect(() => store.addProduct({'name': '', 'price': 1}), throwsA(isA<ShopException>()));
    expect(() => store.addProduct({'name': 'X', 'price': 'abc'}), throwsA(isA<ShopException>()));
    store.addProduct({'name': 'Milk', 'price': 10, 'code': '6001234'});
    expect(() => store.addProduct({'name': 'Other', 'price': 1, 'code': '6001234'}), throwsA(isA<ShopException>()));

    final r = store.importRows([
      {'name': 'Sugar', 'price': '25', 'size': '1kg'}, // update by name + size
      {'name': 'Rice', 'price': 185, 'code': 'R1'}, // new
      {'name': 'Bad', 'price': 'x'}, // skipped
    ]);
    expect(r.added, 1);
    expect(r.updated, 1);
    expect(store.product(p.id)!.price, 25);
    expect(store.productByCode('r1')!.name, 'Rice');
  });

  test('cart totals use current prices and skip out-of-stock items', () {
    final soap = store.addProduct({'name': 'Bar Soap', 'price': 9.5});
    final eggs = store.addProduct({'name': 'Eggs', 'price': 95});
    final c = store.newCart('Ama');
    var v = store.updateCart(c.id, items: {soap.id: 2, eggs.id: 1, 'nope': 3});
    expect(v.total, 114);
    expect(v.count, 3);
    expect(v.lines.length, 2);

    store.updateProduct(soap.id, {'price': 10});
    expect(store.cart(c.id).total, 115);

    store.setInStock(eggs.id, false);
    v = store.cart(c.id);
    expect(v.total, 20);
    expect(v.lines.firstWhere((l) => l.id == eggs.id).instock, false);
  });

  test('paying records a sale with change and locks the cart', () {
    final soap = store.addProduct({'name': 'Bar Soap', 'price': 10});
    final c = store.newCart('Kofi');
    store.updateCart(c.id, items: {soap.id: 3}, status: 'ready');
    expect(store.cart(c.id).isReady, true);
    expect(() => store.payCart(c.id, received: 20), throwsA(isA<ShopException>()));
    final sale = store.payCart(c.id, received: 50);
    expect(sale.total, 30);
    expect(sale.change, 20);
    expect(store.cart(c.id).isPaid, true);
    expect(store.cart(c.id).total, 30);
    // customer can no longer change a paid cart
    expect(store.updateCart(c.id, items: {soap.id: 1}).total, 30);
    expect(store.daySummary().total, 30);
    expect(() => store.payCart(c.id), throwsA(isA<ShopException>()));
    expect(() => store.payCart(store.newCart('').id), throwsA(isA<ShopException>()));
  });

  test('data survives a restart, and backups restore', () async {
    store.addProduct({'name': 'Sugar', 'price': 22});
    store.updateSettings(shop: 'Mama Shop', pin: '4321');
    expect(() => store.updateSettings(pin: '12'), throwsA(isA<ShopException>()));
    final backup = store.backupJson();
    await store.saveNow();

    final again = await ShopStore.open('${dir.path}/data.json');
    expect(again.products.single.name, 'Sugar');
    expect(again.settings.shop, 'Mama Shop');
    again.deleteProduct(again.products.single.id);
    expect(again.products, isEmpty);
    expect(await again.restore(backup), 1);
    await expectLater(again.restore('nonsense'), throwsA(isA<ShopException>()));
    await again.close();
  });

  test('customer app talks to the server over HTTP', () async {
    store.loadSamples();
    final server = ShopServer(store, port: 0 + 18080, asset: (p) async => p == 'shop.html' ? 'hello'.codeUnits : null);
    await server.start();
    addTearDown(server.stop);

    final url = 'http://127.0.0.1:18080';
    expect(await ShopClient.probe(url), 'My Supermarket');
    expect(await ShopClient.probe('http://127.0.0.1:1'), isNull);

    final client = ShopClient(url);
    addTearDown(client.close);
    final (cat, version) = await client.catalog();
    expect(cat.products.length, 12);

    final rice = cat.products.firstWhere((p) => p.name == 'Long Grain Rice');
    var cart = await client.createCart('Esi');
    cart = await client.updateCart(cart.id, items: {rice.id: 2}, status: 'ready');
    expect(cart.total, 370);
    expect(store.openCarts().single.isReady, true);

    // long poll wakes up when the counter takes payment
    final woke = client.poll(store.version);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    store.payCart(cart.id);
    expect(await woke, greaterThan(version));
    expect((await client.getCart(cart.id)).isPaid, true);

    await expectLater(client.getCart('missing'), throwsA(isA<ShopApiException>().having((e) => e.status, 'status', 404)));

    // the web page is served too
    final page = await HttpClient().getUrl(Uri.parse('$url/')).then((r) => r.close());
    expect(page.statusCode, 200);
    await page.drain<void>();
  });

  test('address normalising', () {
    expect(ShopClient.normalize('192.168.43.1'), 'http://192.168.43.1:8080');
    expect(ShopClient.normalize('http://192.168.43.1:8080/'), 'http://192.168.43.1:8080');
    expect(ShopClient.normalize('10.0.0.5:9000'), 'http://10.0.0.5:9000');
  });
}
