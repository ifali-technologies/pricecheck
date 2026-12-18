import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pricecheck_core/server.dart';

const shopPort = 8080;

/// Owns the shop's data and the local server, and tells the screens when anything changes.
class Shop extends ChangeNotifier {
  Shop._(this.store, this.server);

  final ShopStore store;
  final ShopServer server;
  String? serverError;
  List<NetAddress> addresses = [];
  StreamSubscription<String>? _sub;
  Timer? _netTimer;

  static Future<Shop> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final store = await ShopStore.open('${dir.path}/pricecheck/data.json', backupPath: '${dir.path}/pricecheck/backups');
    final server = ShopServer(store, port: shopPort, asset: (path) async {
      try {
        return (await rootBundle.load('assets/web/$path')).buffer.asUint8List();
      } catch (_) {
        return null;
      }
    });
    final shop = Shop._(store, server);
    shop._sub = store.changes.listen((_) => shop.notifyListeners());
    await shop.startServer();
    // the hotspot can be switched on after the app opens: keep the address list fresh
    shop._netTimer = Timer.periodic(const Duration(seconds: 10), (_) => shop.refreshAddresses());
    return shop;
  }

  ShopSettings get settings => store.settings;
  String money(num n) => formatMoney(store.settings.currency, n);

  Future<void> startServer() async {
    try {
      await server.start();
      serverError = null;
    } on SocketException catch (e) {
      serverError = e.osError?.errorCode == 98 || e.osError?.errorCode == 48 || e.osError?.errorCode == 10048
          ? 'Port $shopPort is already in use by another app.'
          : 'The shop server could not start: ${e.message}';
    } catch (e) {
      serverError = 'The shop server could not start: $e';
    }
    await refreshAddresses();
    await _startBackgroundService();
    notifyListeners();
  }

  Future<void> refreshAddresses() async {
    try {
      final list = await ShopServer.addresses();
      final changed = list.map((a) => a.address).join() != addresses.map((a) => a.address).join();
      addresses = list;
      if (changed) notifyListeners();
    } catch (_) {}
  }

  /// The address customers should use: the hotspot or Wi-Fi one, if any.
  NetAddress? get bestAddress => addresses.where((a) => a.score >= 0).firstOrNull;
  String? get customerUrl => bestAddress?.url(shopPort);

  /* ---------- background service (Android) ---------- */
  Future<void> _startBackgroundService() async {
    if (!Platform.isAndroid) return;
    try {
      if (await FlutterForegroundTask.checkNotificationPermission() != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'shop_server',
          channelName: 'Shop server',
          channelDescription: 'Shows while customers can connect to your shop.',
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.nothing(),
          allowWakeLock: true,
          allowWifiLock: true,
        ),
      );
      if (!await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.startService(
          serviceId: 801,
          notificationTitle: 'Your shop is open',
          notificationText: 'Customers can connect over your hotspot. Tap to open.',
          callback: _serviceCallback,
        );
      }
    } catch (e) {
      debugPrint('Background service not started: $e');
    }
  }

  Future<void> askBatteryExemption() async {
    if (Platform.isAndroid && !await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }

  @override
  void dispose() {
    _netTimer?.cancel();
    _sub?.cancel();
    server.stop();
    store.close();
    super.dispose();
  }
}

/// The service only keeps the app process (and so the server) alive; it has no work of its own.
@pragma('vm:entry-point')
void _serviceCallback() => FlutterForegroundTask.setTaskHandler(_KeepAlive());

class _KeepAlive extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}
  @override
  void onRepeatEvent(DateTime timestamp) {}
  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();
}
