import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'screens/counter.dart';
import 'screens/products.dart';
import 'screens/sales.dart';
import 'screens/settings.dart';
import 'shop.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) FlutterForegroundTask.initCommunicationPort();
  WakelockPlus.enable().catchError((_) {}); // keep the screen on at the counter
  final shop = await Shop.open();
  runApp(AdminApp(shop: shop));
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.shop});
  final Shop shop;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: brand);
    return MaterialApp(
      title: 'PriceCheck Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: scheme, useMaterial3: true, appBarTheme: const AppBarTheme(centerTitle: false)),
      darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.dark), useMaterial3: true),
      home: WithForegroundTask(child: Home(shop: shop)),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key, required this.shop});
  final Shop shop;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int _tab = 0;
  late bool _locked = widget.shop.settings.pin.isNotEmpty;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // lock again if the app was away for more than 2 minutes
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _leftAt = DateTime.now();
    if (state == AppLifecycleState.resumed) {
      widget.shop.refreshAddresses();
      if (widget.shop.settings.pin.isNotEmpty && _leftAt != null && DateTime.now().difference(_leftAt!).inMinutes >= 2) {
        setState(() => _locked = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    if (_locked) return PinLock(pin: shop.settings.pin, onUnlock: () => setState(() => _locked = false));
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) {
        final ready = shop.store.openCarts().where((c) => c.isReady).length;
        return Scaffold(
          body: IndexedStack(index: _tab, children: [
            CounterScreen(shop: shop, onOpenSettings: () => setState(() => _tab = 3)),
            ProductsScreen(shop: shop),
            SalesScreen(shop: shop),
            SettingsScreen(shop: shop),
          ]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                icon: Badge(isLabelVisible: ready > 0, label: Text('$ready'), child: const Icon(Icons.point_of_sale_outlined)),
                selectedIcon: Badge(isLabelVisible: ready > 0, label: Text('$ready'), child: const Icon(Icons.point_of_sale)),
                label: 'Counter',
              ),
              const NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Products'),
              const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Sales'),
              const NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
            ],
          ),
        );
      },
    );
  }
}

class PinLock extends StatefulWidget {
  const PinLock({super.key, required this.pin, required this.onUnlock});
  final String pin;
  final VoidCallback onUnlock;
  @override
  State<PinLock> createState() => _PinLockState();
}

class _PinLockState extends State<PinLock> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _try() {
    if (_c.text == widget.pin) return widget.onUnlock();
    setState(() {
      _error = 'Wrong PIN';
      _c.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.lock_outline, size: 48, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 12),
                const Text('Enter your PIN', style: TextStyle(fontSize: 20)),
                const SizedBox(height: 4),
                const Text('Customers can keep shopping while the app is locked.'),
                const SizedBox(height: 20),
                SizedBox(
                  width: 200,
                  child: TextField(
                    controller: _c,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 8,
                    style: const TextStyle(fontSize: 26, letterSpacing: 8),
                    decoration: InputDecoration(border: const OutlineInputBorder(), errorText: _error, counterText: ''),
                    onSubmitted: (_) => _try(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _try, child: const Text('Unlock')),
              ]),
            ),
          ),
        ),
      );
}
