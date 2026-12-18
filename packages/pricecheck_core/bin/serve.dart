// Runs the shop server without the admin app, for testing on a computer:
//   dart run bin/serve.dart [data.json] [web-folder] [port]
import 'dart:io';

import 'package:pricecheck_core/server.dart';

Future<void> main(List<String> args) async {
  final dataPath = args.isNotEmpty ? args[0] : 'data.json';
  final webDir = args.length > 1 ? args[1] : '../../apps/pricecheck_admin/assets/web';
  final port = args.length > 2 ? int.parse(args[2]) : 8080;

  final store = await ShopStore.open(dataPath, backupPath: 'backups');
  if (store.products.isEmpty) store.loadSamples();
  final server = ShopServer(store, port: port, asset: (p) async {
    final f = File('$webDir/$p');
    return await f.exists() ? f.readAsBytes() : null;
  });
  await server.start();
  stdout.writeln('PriceCheck test server on port $port');
  for (final a in await ShopServer.addresses()) {
    stdout.writeln('  ${a.url(port)}  (${a.name})');
  }
  ProcessSignal.sigint.watch().listen((_) async {
    await store.close();
    exit(0);
  });
}
