import 'package:flutter/material.dart';
import 'package:pricecheck_core/server.dart';

import '../shop.dart';
import '../ui.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key, required this.shop});
  final Shop shop;
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  DateTime _day = DateTime.now();

  String get _label {
    final today = localDate(), d = localDate(_day);
    if (d == today) return 'Today';
    if (d == localDate(DateTime.now().subtract(const Duration(days: 1)))) return 'Yesterday';
    return d;
  }

  Future<void> _export(List<Sale> sales) => guard(context, () async {
        if (sales.isEmpty) throw 'No sales to export';
        await shareFile('sales-${localDate(_day)}.csv', toCsv([
          ['time', 'cart', 'customer', 'product', 'size', 'qty', 'price', 'line_total', 'sale_total'],
          for (final s in sales)
            for (final l in s.lines) [timeOf(s.at), s.code, s.name, l.name, l.size, l.qty, l.price.toStringAsFixed(2), l.sub.toStringAsFixed(2), s.total.toStringAsFixed(2)],
        ]), mime: 'text/csv');
      });

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) {
        final sales = shop.store.salesOn(localDate(_day));
        final total = sales.fold(0.0, (a, s) => a + s.total);
        final items = sales.fold(0, (a, s) => a + s.count);
        return Scaffold(
          appBar: AppBar(title: const Text('Sales'), actions: [
            IconButton(tooltip: 'Export day to CSV', icon: const Icon(Icons.ios_share), onPressed: () => _export(sales)),
          ]),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              IconButton(icon: const Icon(Icons.chevron_left), tooltip: 'Previous day', onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 1)))),
              Expanded(
                child: TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2024), lastDate: DateTime.now());
                    if (d != null) setState(() => _day = d);
                  },
                  child: Text(_label, style: const TextStyle(fontSize: 18)),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next day',
                onPressed: localDate(_day) == localDate() ? null : () => setState(() => _day = _day.add(const Duration(days: 1))),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              StatTile(label: 'Total', value: shop.money(total), highlight: true),
              const SizedBox(width: 8),
              StatTile(label: 'Customers', value: '${sales.length}'),
              const SizedBox(width: 8),
              StatTile(label: 'Items sold', value: '$items'),
            ]),
            const SizedBox(height: 16),
            if (sales.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('No sales on this day.', textAlign: TextAlign.center)),
            for (final s in sales)
              Card.outlined(
                child: ExpansionTile(
                  shape: const Border(),
                  leading: Text(timeOf(s.at)),
                  title: Text('#${s.code} ${s.name.isEmpty ? 'Customer' : s.name}'),
                  subtitle: Text('${s.count} items'),
                  trailing: Text(shop.money(s.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    for (final l in s.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Expanded(child: Text('${l.qty} × ${l.name}${l.size.isEmpty ? '' : ' (${l.size})'} @ ${shop.money(l.price)}')),
                          Text(shop.money(l.sub)),
                        ]),
                      ),
                    if (s.received != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('Cash ${shop.money(s.received!)} · change ${shop.money(s.change ?? 0)}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      ),
                  ],
                ),
              ),
          ]),
        );
      },
    );
  }
}
