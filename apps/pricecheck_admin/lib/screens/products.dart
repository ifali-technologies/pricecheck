import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pricecheck_core/server.dart';
import 'package:printing/printing.dart';

import '../pdfs.dart';
import '../shop.dart';
import '../ui.dart';

enum _Stock { all, inStock, out }

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, required this.shop});
  final Shop shop;
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _q = TextEditingController();
  _Stock _stock = _Stock.all;
  String _cat = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
    if (files.isEmpty || !mounted) return;
    await guard(context, () async {
      final rows = parseCsv(utf8.decode(await files.first.readAsBytes(), allowMalformed: true));
      if (rows.isEmpty) throw 'That file is empty';
      final head = rows.first.map((h) => h.trim().toLowerCase()).toList();
      int col(List<String> names) => head.indexWhere(names.contains);
      final ix = (
        name: col(['name', 'product', 'product name', 'item']),
        price: col(['price', 'amount', 'cost']),
        size: col(['size', 'unit']),
        cat: col(['category', 'section']),
        code: col(['barcode', 'code', 'sku']),
        stock: col(['in_stock', 'in stock', 'stock', 'available']),
      );
      if (ix.name < 0 || ix.price < 0) throw 'The CSV needs a "name" and a "price" column';
      String at(List<String> r, int i) => i >= 0 && i < r.length ? r[i].trim() : '';
      final out = [
        for (final r in rows.skip(1))
          if (at(r, ix.name).isNotEmpty)
            <String, dynamic>{
              'name': at(r, ix.name),
              'price': at(r, ix.price),
              if (ix.size >= 0) 'size': at(r, ix.size),
              if (ix.cat >= 0) 'category': at(r, ix.cat),
              if (ix.code >= 0) 'code': at(r, ix.code),
              if (ix.stock >= 0) 'instock': !RegExp(r'^(no|0|false|out)$', caseSensitive: false).hasMatch(at(r, ix.stock)),
            },
      ];
      final res = widget.shop.store.importRows(out);
      if (mounted) toast(context, '${res.added} added, ${res.updated} updated');
    });
  }

  Future<void> _export() => guard(context, () async {
        final list = [...widget.shop.store.products]..sort((a, b) => a.name.compareTo(b.name));
        await shareFile('products.csv', toCsv([
          ['name', 'price', 'size', 'category', 'barcode', 'in_stock'],
          for (final p in list) [p.name, p.price.toStringAsFixed(2), p.size, p.category, p.code, p.instock ? 'yes' : 'no'],
        ]), mime: 'text/csv');
      });

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) {
        final store = shop.store;
        final cats = {for (final p in store.products) if (p.category.isNotEmpty) p.category}.toList()..sort();
        var list = (_q.text.trim().isEmpty ? [...store.products] : searchProducts(store.products, _q.text))
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        if (_cat.isNotEmpty) list = list.where((p) => p.category == _cat).toList();
        if (_stock != _Stock.all) list = list.where((p) => p.instock == (_stock == _Stock.inStock)).toList();
        final outCount = store.products.where((p) => !p.instock).length;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Products'),
            actions: [
              IconButton(
                tooltip: 'Shelf labels',
                icon: const Icon(Icons.local_offer_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LabelsScreen(shop: shop))),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'import') _import();
                  if (v == 'export') _export();
                  if (v == 'samples') shop.store.loadSamples();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'import', child: Text('Import from CSV (Excel)')),
                  const PopupMenuItem(value: 'export', child: Text('Export to CSV')),
                  if (store.products.isEmpty) const PopupMenuItem(value: 'samples', child: Text('Load sample products')),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => editProduct(context, shop),
            icon: const Icon(Icons.add),
            label: const Text('Add product'),
          ),
          body: store.products.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('No products yet.', style: TextStyle(fontSize: 18)),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: () => editProduct(context, shop), child: const Text('Add your first product')),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: _import, child: const Text('Import from CSV (Excel)')),
                      TextButton(onPressed: store.loadSamples, child: const Text('Load sample products to try it out')),
                    ]),
                  ),
                )
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: TextField(
                      controller: _q,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Search products or barcodes',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: _q.text.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  SizedBox(
                    height: 52,
                    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), children: [
                      for (final s in _Stock.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(switch (s) { _Stock.all => 'All', _Stock.inStock => 'Available', _Stock.out => 'Out of stock ($outCount)' }),
                            selected: _stock == s,
                            onSelected: (_) => setState(() => _stock = s),
                          ),
                        ),
                      const VerticalDivider(),
                      for (final c in cats)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FilterChip(label: Text(c), selected: _cat == c, onSelected: (on) => setState(() => _cat = on ? c : '')),
                        ),
                    ]),
                  ),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text('No products match.'))
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 96),
                            itemCount: list.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final p = list[i];
                              return ListTile(
                                title: Text(p.name, style: TextStyle(fontWeight: FontWeight.w600, color: p.instock ? null : Theme.of(context).disabledColor)),
                                subtitle: Text([p.size, p.category, p.code].where((s) => s.isNotEmpty).join(' · ')),
                                onTap: () => editProduct(context, shop, p),
                                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text(shop.money(p.price), style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(width: 6),
                                  Switch(
                                    value: p.instock,
                                    onChanged: (v) {
                                      store.setInStock(p.id, v);
                                      toast(context, '${p.name} is now ${v ? 'available' : 'out of stock'}');
                                    },
                                  ),
                                ]),
                              );
                            },
                          ),
                  ),
                ]),
        );
      },
    );
  }
}

/// Add or edit a product.
Future<void> editProduct(BuildContext context, Shop shop, [Product? p]) async {
  final name = TextEditingController(text: p?.name);
  final price = TextEditingController(text: p == null ? '' : p.price.toStringAsFixed(2));
  final size = TextEditingController(text: p?.size);
  final cat = TextEditingController(text: p?.category);
  final code = TextEditingController(text: p?.code);
  var instock = p?.instock ?? true;
  final cats = {for (final x in shop.store.products) if (x.category.isNotEmpty) x.category}.toList()..sort();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(p == null ? 'Add product' : 'Edit product', style: Theme.of(c).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(controller: name, autofocus: p == null, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Product name *', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
                  decoration: InputDecoration(labelText: 'Price *', prefixText: '${shop.settings.currency} ', border: const OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: size, decoration: const InputDecoration(labelText: 'Size / unit', hintText: '500g, 1L, each', border: OutlineInputBorder()))),
            ]),
            const SizedBox(height: 12),
            TextField(controller: cat, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder())),
            if (cats.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(spacing: 6, runSpacing: -4, children: [
                  for (final x in cats) ActionChip(label: Text(x), visualDensity: VisualDensity.compact, onPressed: () => setSheet(() => cat.text = x)),
                ]),
              ),
            const SizedBox(height: 12),
            TextField(controller: code, decoration: const InputDecoration(labelText: 'Barcode', hintText: 'Leave blank to make one', border: OutlineInputBorder())),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Available (in stock)'), value: instock, onChanged: (v) => setSheet(() => instock = v)),
            const SizedBox(height: 8),
            Row(children: [
              if (p != null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error),
                  onPressed: () async {
                    if (!await confirm(c, title: 'Delete ${p.name}?', message: 'It is removed from the shop and from any open carts.', ok: 'Delete', danger: true)) return;
                    shop.store.deleteProduct(p.id);
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('Delete'),
                ),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => guard(c, () async {
                  final data = {'name': name.text, 'price': price.text, 'size': size.text, 'category': cat.text, 'code': code.text, 'instock': instock};
                  if (p == null) {
                    shop.store.addProduct(data);
                  } else {
                    shop.store.updateProduct(p.id, data);
                  }
                  if (c.mounted) Navigator.pop(c);
                }),
                child: const Text('Save'),
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
}

/// Pick products and print their shelf labels.
class LabelsScreen extends StatefulWidget {
  const LabelsScreen({super.key, required this.shop});
  final Shop shop;
  @override
  State<LabelsScreen> createState() => _LabelsScreenState();
}

class _LabelsScreenState extends State<LabelsScreen> {
  final _picked = <String>{};
  bool _onlyChanged = true;

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) {
        final all = [...shop.store.products]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        final list = _onlyChanged ? all.where((p) => p.needsLabel).toList() : all;
        final selected = all.where((p) => _picked.contains(p.id)).toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Shelf labels'), actions: [
            TextButton(onPressed: () => setState(() => _picked.addAll(list.map((p) => p.id))), child: const Text('Select all')),
          ]),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: selected.isEmpty
                        ? null
                        : () {
                            shop.store.markPrinted(_picked);
                            setState(_picked.clear);
                            toast(context, 'Marked as printed');
                          },
                    child: const Text('Mark as printed'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.print),
                    onPressed: selected.isEmpty
                        ? null
                        : () => guard(context, () async {
                              await Printing.layoutPdf(name: 'Shelf labels', onLayout: (_) => labelsPdf(shop.settings, selected));
                            }),
                    label: Text('Print ${selected.length}'),
                  ),
                ),
              ]),
            ),
          ),
          body: Column(children: [
            SwitchListTile(
              title: const Text('Only labels that need printing'),
              subtitle: const Text('New products, and products whose price changed'),
              value: _onlyChanged,
              onChanged: (v) => setState(() => _onlyChanged = v),
            ),
            const Divider(height: 1),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text(all.isEmpty ? 'No products yet.' : 'All labels are up to date.'))
                  : ListView(children: [
                      for (final p in list)
                        CheckboxListTile(
                          value: _picked.contains(p.id),
                          onChanged: (v) => setState(() => v == true ? _picked.add(p.id) : _picked.remove(p.id)),
                          title: Text(p.name),
                          subtitle: Text(p.needsLabel ? (p.printedPrice == null ? 'Never printed' : 'Label says ${shop.money(p.printedPrice!)}') : 'Up to date'),
                          secondary: Text(shop.money(p.price), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}
