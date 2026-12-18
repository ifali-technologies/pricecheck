import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens.dart';
import 'session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = ShopSession(await SharedPreferences.getInstance());
  runApp(CustomerApp(session: session));
  session.init();
}

class CustomerApp extends StatelessWidget {
  const CustomerApp({super.key, required this.session});
  final ShopSession session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PriceCheck',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final screen = switch (session.stage) {
            Stage.finding => const FindingScreen(),
            Stage.notFound => NotFoundScreen(session: session),
            Stage.start => StartScreen(session: session),
            Stage.shopping => ShopScreen(session: session),
            Stage.ready => ReadyScreen(session: session),
            Stage.paid => PaidScreen(session: session),
          };
          return Column(children: [
            if (session.offline && session.stage.index > Stage.notFound.index)
              Material(
                color: const Color(0xFFB42318),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text("Can't reach the shop. Stay on the shop Wi-Fi. Your cart is saved.",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13)),
                      ),
                    ]),
                  ),
                ),
              ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: session.offline, child: screen)),
          ]);
        },
      ),
    );
  }
}
