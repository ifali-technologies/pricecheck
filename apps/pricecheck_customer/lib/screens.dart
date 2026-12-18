import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pricecheck_core/pricecheck_core.dart';

import 'session.dart';
import 'theme.dart';

void toast(BuildContext context, String msg) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));

String _items(int n) => '$n item${n == 1 ? '' : 's'}';

/// Opens the camera and returns the first barcode or QR code it reads.
Future<String?> scanCode(BuildContext context, {required String title}) =>
    Navigator.push<String>(context, MaterialPageRoute(builder: (_) => _Scanner(title: title)));

class _Scanner extends StatefulWidget {
  const _Scanner({required this.title});
  final String title;
  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        appBar: AppBar(title: Text(widget.title), backgroundColor: Colors.transparent, foregroundColor: Colors.white,
            titleTextStyle: const TextStyle(fontFamily: 'Rubik', fontSize: 18, fontWeight: FontWeight.w500, color: Colors.white)),
        body: Stack(alignment: Alignment.center, children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              final v = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
              if (v == null || _done) return;
              _done = true;
              Navigator.pop(context, v);
            },
            errorBuilder: (_, e) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('The camera could not start. Allow camera access in your phone settings.\n\n${e.errorCode.name}',
                    textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              ),
            ),
          ),
          IgnorePointer(
            child: Container(
              width: 280,
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(color: Brand.lime, width: 3),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x88000000), spreadRadius: 2000)],
              ),
            ),
          ),
          const Positioned(
            bottom: 60,
            child: Text('Hold the code inside the frame', style: TextStyle(color: Colors.white70, fontSize: 15)),
          ),
        ]),
      );
}

/* ---------------- shared pieces ---------------- */

/// Big emerald header used on the welcome screens.
class _Hero extends StatelessWidget {
  const _Hero({required this.icon, required this.title, required this.subtitle, this.trailing});
  final IconData icon;
  final String title, subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: Brand.heroGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        ),
        child: SafeArea(
          bottom: false,
          child: Stack(children: [
            Positioned(right: -40, top: -30, child: _Ring(size: 180)),
            Positioned(right: 50, top: 90, child: _Ring(size: 70)),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Brand.lime, borderRadius: BorderRadius.circular(16)),
                    child: Icon(icon, color: Brand.ink, size: 26),
                  ),
                  const Spacer(),
                  ?trailing,
                ]),
                const SizedBox(height: 28),
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1, height: 1.1)),
                const SizedBox(height: 10),
                Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 16, height: 1.4)),
              ]),
            ),
          ]),
        ),
      );
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .09), width: size * .12)),
      );
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.text);
  final int n;
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
          child: Text('$n', style: TextStyle(fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
        ),
        const SizedBox(width: 14),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 4), child: Text(text, style: const TextStyle(fontSize: 15, height: 1.4)))),
      ]),
    );
  }
}

/// Title bar used on the shopping screens: shop name with a small store badge.
class _ShopTitle extends StatelessWidget {
  const _ShopTitle(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.storefront_rounded, color: Brand.lime, size: 18),
        ),
        const SizedBox(width: 10),
        Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
      ]);
}

/* ---------------- finding the shop ---------------- */

class FindingScreen extends StatelessWidget {
  const FindingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(alignment: Alignment.center, children: [
            SizedBox(width: 96, height: 96, child: CircularProgressIndicator(strokeWidth: 3, strokeCap: StrokeCap.round, color: cs.primary)),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(22)),
              child: const Icon(Icons.wifi_find_rounded, color: Brand.lime, size: 30),
            ),
          ]),
          const SizedBox(height: 28),
          Text('Looking for the shop…', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text('Checking the Wi-Fi you are on', style: TextStyle(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class NotFoundScreen extends StatefulWidget {
  const NotFoundScreen({super.key, required this.session});
  final ShopSession session;
  @override
  State<NotFoundScreen> createState() => _NotFoundScreenState();
}

class _NotFoundScreenState extends State<NotFoundScreen> {
  final _addr = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _addr.dispose();
    super.dispose();
  }

  Future<void> _connect(String input) async {
    setState(() => _busy = true);
    final ok = await widget.session.connect(input);
    if (mounted) {
      setState(() => _busy = false);
      if (!ok) toast(context, "No shop found at that address. Check you're on the shop Wi-Fi.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        const _Hero(
          icon: Icons.wifi_find_rounded,
          title: 'Connect to\nthe shop',
          subtitle: 'Join the shop Wi-Fi and we will find it for you. No internet needed.',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Panel(
              child: Column(children: const [
                _Step(1, "Join the shop's Wi-Fi. The name is on the poster at the entrance."),
                _Step(2, 'If your phone says "No internet", tap Stay connected.'),
                _Step(3, 'Come back here and tap Try again.'),
              ]),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: _busy ? null : widget.session.findShop,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again', style: TextStyle(fontSize: 17)),
            ),
            if (!kIsWeb) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: _busy
                    ? null
                    : () async {
                        final v = await scanCode(context, title: 'Scan the shop poster');
                        if (v != null && v.startsWith('http')) {
                          await _connect(v);
                        } else if (v != null && context.mounted) {
                          toast(context, v.startsWith('WIFI:') ? 'That is the Wi-Fi code. Join the Wi-Fi in your phone settings, then scan "Open the shop".' : 'That is not the shop code.');
                        }
                      },
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan the poster'),
              ),
            ],
            const SizedBox(height: 20),
            Panel(
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(Icons.keyboard_rounded, color: cs.onSurfaceVariant),
                  title: const Text('Type the shop address', style: TextStyle(fontWeight: FontWeight.w500)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    TextField(
                      controller: _addr,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(hintText: 'e.g. 192.168.43.1'),
                      onSubmitted: _connect,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(onPressed: _busy ? null : () => _connect(_addr.text), child: const Text('Connect')),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.session.message != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Tag(widget.session.message!, bg: cs.errorContainer, fg: cs.onErrorContainer, icon: Icons.error_outline_rounded),
              ),
          ]),
        ),
      ]),
    );
  }
}

/* ---------------- start ---------------- */

class StartScreen extends StatefulWidget {
  const StartScreen({super.key, required this.session});
  final ShopSession session;
  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late final _name = TextEditingController(text: widget.session.name);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await widget.session.startCart(_name.text);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        _Hero(
          icon: Icons.shopping_bag_rounded,
          title: 'Welcome to\n${s.catalog?.shop ?? 'the shop'}',
          subtitle: 'Add items as you pick them. The cashier sees your list and total, so checkout is quick.',
          trailing: IconButton(
            tooltip: 'Change shop',
            style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .12), foregroundColor: Colors.white),
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: s.changeShop,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Panel(
              child: Column(children: const [
                _Step(1, 'Find each item and tap Add, or scan its barcode.'),
                _Step(2, "Tap I'm ready to pay when you're done."),
                _Step(3, 'Show your cart number at the counter.'),
              ]),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Your name (optional)', prefixIcon: Icon(Icons.person_outline_rounded)),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
              onPressed: _busy ? null : _start,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                Text('Start shopping', style: TextStyle(fontSize: 18)),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/* ---------------- shopping ---------------- */

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.session});
  final ShopSession session;
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _q = TextEditingController();
  String _cat = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final s = widget.session;
    final code = await scanCode(context, title: 'Scan a product barcode');
    if (code == null || !mounted) return;
    final p = s.catalog?.products.where((p) => p.code.toLowerCase() == code.trim().toLowerCase()).firstOrNull;
    if (p == null) return toast(context, 'This product is not in the shop list. Search for it by name.');
    if (!p.instock) return toast(context, '${p.name} is out of stock');
    s.setQty(p.id, s.qtyOf(p.id) + 1);
    toast(context, 'Added ${p.name} · ${s.money(p.price)}');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final cs = Theme.of(context).colorScheme;
    final products = s.catalog?.products ?? const <Product>[];
    final cats = {for (final p in products) if (p.category.isNotEmpty) p.category}.toList()..sort();
    var list = _q.text.trim().isEmpty ? [...products] : searchProducts(products, _q.text);
    if (_cat.isNotEmpty) list = list.where((p) => p.category == _cat).toList();
    list.sort((a, b) => a.instock != b.instock ? (a.instock ? -1 : 1) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final t = s.totals;

    return Scaffold(
      appBar: AppBar(
        title: _ShopTitle(s.catalog?.shop ?? 'Shop'),
        actions: [
          if (s.cart != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Tag('Cart #${s.cart!.code}', bg: Brand.ink, fg: Brand.lime, icon: Icons.shopping_basket_rounded),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _q,
                  decoration: InputDecoration(
                    hintText: 'Search products…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _q.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(_q.clear)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: cs.outlineVariant)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: cs.outlineVariant)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: cs.primary, width: 2)),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (!kIsWeb) ...[
                const SizedBox(width: 10),
                IconButton.filled(
                  tooltip: 'Scan a barcode',
                  style: IconButton.styleFrom(backgroundColor: Brand.ink, foregroundColor: Brand.lime, fixedSize: const Size(52, 52)),
                  onPressed: _scan,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                ),
              ],
            ]),
          ),
        ),
      ),
      body: Stack(children: [
        Column(children: [
          if (cats.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), children: [
                for (final c in ['', ...cats])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(c.isEmpty ? 'All' : c),
                      selected: _cat == c,
                      onSelected: (_) => setState(() => _cat = c),
                    ),
                  ),
              ]),
            ),
          Expanded(
            child: list.isEmpty
                ? _Empty(
                    icon: products.isEmpty ? Icons.inventory_2_outlined : Icons.search_off_rounded,
                    text: products.isEmpty ? 'The shop has not added products yet.' : 'Nothing matches your search.',
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, t.count == 0 ? 24 : 120),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _ProductRow(session: s, p: list[i]),
                  ),
          ),
        ]),
        // floating cart bar
        AnimatedPositioned(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          left: 16,
          right: 16,
          bottom: t.count == 0 ? -120 : 16,
          child: SafeArea(
            top: false,
            child: _CartBar(
              total: s.money(t.total),
              count: t.count,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CartScreen(session: s))),
            ),
          ),
        ),
      ]),
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({required this.total, required this.count, required this.onTap});
  final String total;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Brand.ink,
        elevation: 10,
        shadowColor: const Color(0x55000000),
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(total, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.5)),
                  Text(_items(count), style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 13)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(color: Brand.lime, borderRadius: BorderRadius.circular(18)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('View cart', style: TextStyle(color: Brand.ink, fontWeight: FontWeight.w700, fontSize: 15)),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, color: Brand.ink, size: 18),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: cs.surfaceContainer, shape: BoxShape.circle),
            child: Icon(icon, size: 36, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
        ]),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.session, required this.p});
  final ShopSession session;
  final Product p;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = session.qtyOf(p.id);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Brand.radius),
        border: Border.all(color: q > 0 ? cs.primary : cs.outlineVariant, width: q > 0 ? 1.6 : 1),
      ),
      child: Row(children: [
        Monogram(p.name, size: 52, dim: !p.instock),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name,
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16, color: p.instock ? cs.onSurface : cs.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            if (p.size.isNotEmpty) Text(p.size, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 4),
            Text(session.money(p.price),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: p.instock ? cs.primary : cs.onSurfaceVariant,
                  decoration: p.instock ? null : TextDecoration.lineThrough,
                )),
          ]),
        ),
        const SizedBox(width: 8),
        if (!p.instock)
          const Tag('Out of stock')
        else
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: q == 0
                ? IconButton.filled(
                    key: const ValueKey('add'),
                    tooltip: 'Add',
                    style: IconButton.styleFrom(backgroundColor: Brand.ink, foregroundColor: Brand.lime, fixedSize: const Size(46, 46)),
                    onPressed: () => session.setQty(p.id, 1),
                    icon: const Icon(Icons.add_rounded),
                  )
                : QtyStep(key: const ValueKey('step'), qty: q, onChanged: (v) => session.setQty(p.id, v)),
          ),
      ]),
    );
  }
}

class QtyStep extends StatelessWidget {
  const QtyStep({super.key, required this.qty, required this.onChanged});
  final int qty;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget btn(IconData i, String tip, int v) => SizedBox(
          width: 36,
          height: 36,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: tip,
            style: IconButton.styleFrom(backgroundColor: cs.surfaceContainerLowest),
            icon: Icon(i, size: 18),
            onPressed: () => onChanged(v),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(qty == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, 'Remove one', qty - 1),
        SizedBox(
          width: 30,
          child: Text('$qty', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: cs.onPrimaryContainer)),
        ),
        btn(Icons.add_rounded, 'Add one', qty + 1),
      ]),
    );
  }
}

/* ---------------- cart ---------------- */

class CartScreen extends StatelessWidget {
  const CartScreen({super.key, required this.session});
  final ShopSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final s = session;
        final cs = Theme.of(context).colorScheme;
        final lines = s.lines, t = s.totals;
        // the cashier took payment (or the cart moved on) while this screen was open
        if (s.stage != Stage.shopping) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
          });
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Your cart')),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Panel(
                gradient: Brand.inkGradient,
                padding: const EdgeInsets.all(18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Total', style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 14)),
                        Text(s.money(t.total), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1)),
                      ]),
                    ),
                    Text(_items(t.count), style: TextStyle(color: Colors.white.withValues(alpha: .6))),
                  ]),
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      backgroundColor: Brand.lime,
                      foregroundColor: Brand.ink,
                      disabledBackgroundColor: Colors.white.withValues(alpha: .12),
                      disabledForegroundColor: Colors.white38,
                    ),
                    onPressed: t.count == 0 || s.offline
                        ? null
                        : () async {
                            await s.readyToPay();
                            if (context.mounted && s.stage == Stage.ready) Navigator.popUntil(context, (r) => r.isFirst);
                          },
                    child: const Text("I'm ready to pay", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Keep shopping'),
                  ),
                ]),
              ),
            ),
          ),
          body: lines.isEmpty
              ? const _Empty(icon: Icons.shopping_basket_outlined, text: 'Your cart is empty.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: lines.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final l = lines[i];
                    return Panel(
                      padding: const EdgeInsets.all(12),
                      color: l.instock ? null : const Color(0xFFFFF4D6),
                      child: Row(children: [
                        Monogram(l.name, size: 46, dim: !l.instock),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.name, style: TextStyle(fontWeight: FontWeight.w500, color: l.instock ? null : Brand.ink)),
                            Text('${l.size.isEmpty ? '' : '${l.size} · '}${s.money(l.price)} each',
                                style: TextStyle(fontSize: 13, color: l.instock ? cs.onSurfaceVariant : Brand.muted)),
                            if (!l.instock)
                              const Text('Now out of stock, not counted', style: TextStyle(fontSize: 12, color: Color(0xFFB45309), fontWeight: FontWeight.w500)),
                            const SizedBox(height: 4),
                            Text(s.money(l.instock ? l.sub : 0), style: TextStyle(fontWeight: FontWeight.w700, color: l.instock ? cs.onSurface : Brand.muted)),
                          ]),
                        ),
                        QtyStep(qty: l.qty, onChanged: (v) => s.setQty(l.id, v)),
                      ]),
                    );
                  },
                ),
        );
      },
    );
  }
}

/* ---------------- ready / paid ---------------- */

class _Receipt extends StatelessWidget {
  const _Receipt({required this.session, required this.lines});
  final ShopSession session;
  final List<CartLine> lines;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('RECEIPT', style: TextStyle(fontSize: 12, letterSpacing: 1.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
        const SizedBox(height: 8),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(8)),
                child: Text('${l.qty}×', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('${l.name}${l.size.isEmpty ? '' : ' (${l.size})'}')),
              Text(session.money(l.sub), style: const TextStyle(fontWeight: FontWeight.w500)),
            ]),
          ),
      ]),
    );
  }
}

class ReadyScreen extends StatelessWidget {
  const ReadyScreen({super.key, required this.session});
  final ShopSession session;
  @override
  Widget build(BuildContext context) {
    final s = session;
    final cs = Theme.of(context).colorScheme;
    final t = s.totals;
    return Scaffold(
      appBar: AppBar(title: _ShopTitle(s.catalog?.shop ?? 'Shop')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        Panel(
          gradient: Brand.inkGradient,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
          child: Column(children: [
            const Tag('Ready to pay', bg: Color(0x22CDF464), fg: Brand.lime, icon: Icons.check_circle_rounded),
            const SizedBox(height: 18),
            Text('Show this number at the counter', style: TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 15)),
            const SizedBox(height: 4),
            FittedBox(
              child: Text('#${s.cart?.code ?? ''}',
                  style: const TextStyle(fontSize: 104, fontWeight: FontWeight.w700, color: Brand.lime, height: 1.05, letterSpacing: -3)),
            ),
            const SizedBox(height: 10),
            Container(height: 1, color: Colors.white.withValues(alpha: .12)),
            const SizedBox(height: 14),
            Row(children: [
              Text(_items(t.count), style: TextStyle(color: Colors.white.withValues(alpha: .7))),
              const Spacer(),
              Text(s.money(t.total), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -.5)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        _Receipt(session: s, lines: s.lines.where((l) => l.instock).toList()),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: s.keepShopping,
          icon: const Icon(Icons.add_shopping_cart_rounded),
          label: const Text('Add more items'),
        ),
        const SizedBox(height: 14),
        Text("Prices are the shop's current prices. The cashier will check your items.",
            textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
      ]),
    );
  }
}

class PaidScreen extends StatelessWidget {
  const PaidScreen({super.key, required this.session});
  final ShopSession session;
  @override
  Widget build(BuildContext context) {
    final s = session, c = s.cart!;
    return Scaffold(
      appBar: AppBar(title: _ShopTitle(s.catalog?.shop ?? 'Shop')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        Panel(
          gradient: Brand.heroGradient,
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          child: Column(children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(color: Brand.lime, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 40, color: Brand.ink),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Paid. Thank you!', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(s.money(c.total), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -1.5)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              Tag('${c.count} items', bg: Colors.white.withValues(alpha: .14), fg: Colors.white),
              if (c.received != null) Tag('Paid ${s.money(c.received!)}', bg: Colors.white.withValues(alpha: .14), fg: Colors.white),
              if ((c.change ?? 0) > 0) Tag('Change ${s.money(c.change!)}', bg: Brand.lime, fg: Brand.ink),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        _Receipt(session: s, lines: c.lines),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: s.newCart,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Start a new cart', style: TextStyle(fontSize: 17)),
        ),
      ]),
    );
  }
}
