import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pricecheck_core/server.dart';

import '../shop.dart';
import '../ui.dart';

class CounterScreen extends StatefulWidget {
  const CounterScreen({super.key, required this.shop, required this.onOpenSettings});
  final Shop shop;
  final VoidCallback onOpenSettings;

  @override
  State<CounterScreen> createState() => _CounterScreenState();
}

class _CounterScreenState extends State<CounterScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {})); // keep "x min ago" fresh
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) {
        final carts = shop.store.openCarts()
          ..sort((a, b) => a.isReady != b.isReady ? (a.isReady ? -1 : 1) : b.updated.compareTo(a.updated)); // ready first, newest first
        final ready = carts.where((c) => c.isReady).length;
        final today = shop.store.daySummary();
        return Scaffold(
          appBar: AppBar(title: Text(shop.settings.shop)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final c = shop.store.newCart('Walk-in');
              await Navigator.push(context, MaterialPageRoute(builder: (_) => CartScreen(shop: shop, cartId: c.id)));
            },
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Walk-in customer'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              _ServerBanner(shop: shop, onTap: widget.onOpenSettings),
              const SizedBox(height: 12),
              Row(children: [
                StatTile(label: 'Ready to pay', value: '$ready', highlight: true),
                const SizedBox(width: 8),
                StatTile(label: 'Shopping', value: '${carts.length - ready}'),
                const SizedBox(width: 8),
                StatTile(label: 'Sales today', value: shop.money(today.total)),
              ]),
              const SizedBox(height: 18),
              Text('Customer carts', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (carts.isEmpty)
                const Card.outlined(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No customers shopping right now.\nCarts appear here as soon as a customer starts shopping on their phone.', textAlign: TextAlign.center),
                  ),
                ),
              for (final c in carts) _CartCard(shop: shop, cart: c),
            ],
          ),
        );
      },
    );
  }
}

class _ServerBanner extends StatelessWidget {
  const _ServerBanner({required this.shop, required this.onTap});
  final Shop shop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final err = shop.serverError;
    final url = shop.customerUrl;
    final ok = err == null && url != null;
    return Material(
      color: ok ? cs.primaryContainer : cs.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: err != null ? shop.startServer : onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(ok ? Icons.wifi_tethering : Icons.wifi_tethering_error, color: ok ? cs.onPrimaryContainer : cs.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                err ?? (url == null ? 'Turn on your hotspot (or join the shop Wi-Fi) so customers can connect.' : 'Shop is open. Customers connect to $url'),
                style: TextStyle(color: ok ? cs.onPrimaryContainer : cs.onErrorContainer),
              ),
            ),
            Icon(err != null ? Icons.refresh : Icons.qr_code_2, color: ok ? cs.onPrimaryContainer : cs.onErrorContainer),
          ]),
        ),
      ),
    );
  }
}

class _CartCard extends StatelessWidget {
  const _CartCard({required this.shop, required this.cart});
  final Shop shop;
  final CartView cart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card.outlined(
      color: cart.isReady ? cs.primaryContainer.withValues(alpha: .5) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cart.isReady ? cs.primary : cs.outlineVariant, width: cart.isReady ? 2 : 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Text('#${cart.code}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: cs.primary)),
        title: Text(cart.name.isEmpty ? 'Customer' : cart.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${cart.isReady ? 'Ready to pay' : 'Shopping'} · ${cart.count} item${cart.count == 1 ? '' : 's'} · ${ago(cart.updated)}'),
        trailing: Text(shop.money(cart.total), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CartScreen(shop: shop, cartId: cart.id))),
      ),
    );
  }
}

/// One customer's cart at the counter: check items, adjust, take payment.
class CartScreen extends StatefulWidget {
  const CartScreen({super.key, required this.shop, required this.cartId});
  final Shop shop;
  final String cartId;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _cash = TextEditingController();

  @override
  void dispose() {
    _cash.dispose();
    super.dispose();
  }

  CartView? get _cart {
    try {
      final c = widget.shop.store.cart(widget.cartId);
      return c.isPaid ? null : c;
    } catch (_) {
      return null;
    }
  }

  void _setQty(String productId, int qty) =>
      guard(context, () async => widget.shop.store.setCartQty(widget.cartId, productId, qty));

  Future<void> _addItem(CartView cart) async {
    final p = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProductPicker(shop: widget.shop),
    );
    if (p == null) return;
    final have = cart.lines.where((l) => l.id == p.id).firstOrNull?.qty ?? 0;
    _setQty(p.id, have + 1);
  }

  Future<void> _pay(CartView cart) async {
    final got = double.tryParse(_cash.text.trim());
    if (got != null && got > 0 && got < cart.total) return toast(context, 'Cash received is less than the total');
    final ok = await confirm(context,
        title: 'Mark #${cart.code} as paid?',
        message: 'Total ${widget.shop.money(cart.total)} for ${cart.count} item${cart.count == 1 ? '' : 's'}.'
            '${got != null && got > 0 ? '\nChange: ${widget.shop.money(got - cart.total)}' : ''}',
        ok: 'Mark as paid');
    if (!ok || !mounted) return;
    await guard(context, () async {
      widget.shop.store.payCart(cart.id, received: got);
      toast(context, '#${cart.code} paid: ${widget.shop.money(cart.total)}');
      Navigator.pop(context);
    });
  }

  Future<void> _cancel(CartView cart) async {
    if (!await confirm(context, title: 'Cancel cart #${cart.code}?', message: 'The cart is removed and nothing is recorded as sold.', ok: 'Cancel cart', danger: true)) return;
    widget.shop.store.deleteCart(cart.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.shop,
      builder: (context, _) {
        final cart = _cart;
        if (cart == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('This cart is no longer open.')));
        }
        final money = widget.shop.money;
        final got = double.tryParse(_cash.text.trim());
        final change = got == null || got <= 0 ? null : got - cart.total;
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: Text('#${cart.code} ${cart.name.isEmpty ? 'Customer' : cart.name}'),
            actions: [IconButton(tooltip: 'Cancel cart', icon: const Icon(Icons.delete_outline), onPressed: () => _cancel(cart))],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Chip(
                  label: Text(cart.isReady ? 'Ready to pay' : 'Still shopping'),
                  backgroundColor: cart.isReady ? cs.primaryContainer : null,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text('Started ${timeOf(cart.created)} · changed ${ago(cart.updated)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
              ]),
              const SizedBox(height: 8),
              if (cart.lines.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No items yet.', textAlign: TextAlign.center)),
              for (final l in cart.lines)
                Container(
                  color: l.instock ? null : Colors.amber.withValues(alpha: .15),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${l.size.isEmpty ? '' : '${l.size} · '}${money(l.price)} each${l.instock ? '' : ' · out of stock, not counted'}',
                            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                      ]),
                    ),
                    QtyStepper(qty: l.qty, onChanged: (q) => _setQty(l.id, q)),
                    SizedBox(width: 92, child: Text(money(l.instock ? l.sub : 0), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
                  ]),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => _addItem(cart), icon: const Icon(Icons.add), label: const Text('Add an item')),
              const Divider(height: 32, thickness: 2),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total', style: TextStyle(fontSize: 18)),
                Text(money(cart.total), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: _cash,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Cash received (optional)', border: OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
              if (change != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(change >= 0 ? 'Change: ${money(change)}' : 'Short by ${money(-change)}',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: change >= 0 ? cs.primary : cs.error)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                onPressed: cart.count == 0 ? null : () => _pay(cart),
                child: const Text('Mark as paid'),
              ),
              const SizedBox(height: 8),
              Text("Check the customer's basket against this list before taking payment.", style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ],
          ),
        );
      },
    );
  }
}

/// Search and pick a product. A USB/Bluetooth barcode scanner can type into the search box.
class ProductPicker extends StatefulWidget {
  const ProductPicker({super.key, required this.shop});
  final Shop shop;
  @override
  State<ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<ProductPicker> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.shop.store;
    final list = (_q.text.trim().isEmpty ? [...store.products] : searchProducts(store.products, _q.text))
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _q,
            autofocus: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Product name or barcode', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
            onSubmitted: (v) {
              final p = store.productByCode(v) ?? (list.length == 1 ? list.first : null);
              if (p != null && p.instock) Navigator.pop(context, p);
            },
          ),
        ),
        Expanded(
          child: ListView(children: [
            for (final p in list)
              ListTile(
                enabled: p.instock,
                title: Text(p.name),
                subtitle: Text([p.size, p.category].where((s) => s.isNotEmpty).join(' · ')),
                trailing: Text(p.instock ? widget.shop.money(p.price) : 'Out of stock', style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(context, p),
              ),
          ]),
        ),
      ]),
    );
  }
}
