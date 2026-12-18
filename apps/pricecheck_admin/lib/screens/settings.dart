import 'dart:convert';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pricecheck_core/server.dart';
import 'package:printing/printing.dart';

import '../pdfs.dart';
import '../shop.dart';
import '../ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.shop});
  final Shop shop;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _shopName = TextEditingController(text: widget.shop.settings.shop);
  late final _currency = TextEditingController(text: widget.shop.settings.currency);
  late final _wifi = TextEditingController(text: widget.shop.settings.wifiName);
  late final _wifiPass = TextEditingController(text: widget.shop.settings.wifiPass);
  final _pin = TextEditingController();
  String? _url;

  @override
  void dispose() {
    for (final c in [_shopName, _currency, _wifi, _wifiPass, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() => guard(context, () async {
        widget.shop.store.updateSettings(shop: _shopName.text, currency: _currency.text, wifiName: _wifi.text, wifiPass: _wifiPass.text);
        FocusScope.of(context).unfocus();
        toast(context, 'Settings saved');
      });

  Future<void> _setPin(bool remove) => guard(context, () async {
        widget.shop.store.updateSettings(pin: remove ? '' : _pin.text.trim());
        _pin.clear();
        if (mounted) toast(context, remove ? 'PIN lock removed' : 'PIN saved. The app asks for it when opened.');
        setState(() {});
      });

  Future<void> _restore() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    if (files.isEmpty || !mounted) return;
    final text = utf8.decode(await files.first.readAsBytes(), allowMalformed: true);
    if (!mounted) return;
    if (!await confirm(context,
        title: 'Restore this backup?',
        message: 'All products, carts and sales are replaced by the backup. A copy of the current data is kept on the phone.',
        ok: 'Restore',
        danger: true)) {
      return;
    }
    if (!mounted) return;
    await guard(context, () async {
      final n = await widget.shop.store.restore(text);
      if (mounted) toast(context, 'Backup restored: $n products');
    });
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: shop,
      builder: (context, _) {
        final s = shop.settings;
        final urls = [for (final a in shop.addresses) (url: a.url(shopPort), name: a.name)];
        final url = urls.any((u) => u.url == _url) ? _url! : (shop.customerUrl ?? (urls.isEmpty ? null : urls.first.url));
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            // ---------- customers connect ----------
            Text('Customers connect', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('1. Turn on this phone\'s hotspot (Settings → Hotspot). No data bundle is needed.\n'
                      '2. Customers join it, then open the PriceCheck app or scan the poster.'),
                  const SizedBox(height: 12),
                  if (url == null)
                    Text('No hotspot or Wi-Fi found yet. Turn on the hotspot, then come back here.', style: TextStyle(color: cs.error))
                  else ...[
                    if (urls.length > 1)
                      DropdownButtonFormField<String>(
                        initialValue: url,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Address customers use', border: OutlineInputBorder()),
                        items: [for (final u in urls) DropdownMenuItem(value: u.url, child: Text('${u.url}  (${u.name})', overflow: TextOverflow.ellipsis))],
                        onChanged: (v) => setState(() => _url = v),
                      )
                    else
                      SelectableText(url, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      if (s.wifiName.isNotEmpty) _QrCard(data: wifiQrData(s), title: 'Join Wi-Fi', sub: s.wifiName),
                      _QrCard(data: url, title: 'Open the shop', sub: 'No app? Scan this'),
                    ]),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      icon: const Icon(Icons.print),
                      label: const Text('Print the door poster'),
                      onPressed: () => guard(context, () async {
                        await Printing.layoutPdf(name: 'Customer poster', onLayout: (_) => posterPdf(s, url));
                      }),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextButton.icon(
                    icon: const Icon(Icons.battery_saver),
                    label: const Text('Stop Android from closing the shop server'),
                    onPressed: shop.askBatteryExemption,
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 24),

            // ---------- shop ----------
            Text('Shop', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(controller: _shopName, decoration: const InputDecoration(labelText: 'Shop name', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _currency, decoration: const InputDecoration(labelText: 'Currency symbol', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _wifi, decoration: const InputDecoration(labelText: 'Hotspot / Wi-Fi name', helperText: 'For the poster', border: OutlineInputBorder()))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _wifiPass, decoration: const InputDecoration(labelText: 'Password', helperText: ' ', border: OutlineInputBorder()))),
            ]),
            const SizedBox(height: 12),
            FilledButton(onPressed: _save, child: const Text('Save')),
            const SizedBox(height: 24),

            // ---------- PIN ----------
            Text('App lock', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(s.pin.isEmpty ? 'No PIN set. Anyone holding this phone can change prices.' : 'The app asks for your PIN when it is opened.',
                style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  decoration: InputDecoration(labelText: s.pin.isEmpty ? 'New PIN (4–8 digits)' : 'Change PIN', border: const OutlineInputBorder(), counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(onPressed: () => _setPin(false), child: const Text('Set PIN')),
            ]),
            if (s.pin.isNotEmpty) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => _setPin(true), child: const Text('Remove PIN lock'))),
            const SizedBox(height: 24),

            // ---------- backup ----------
            Text('Backup', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('A copy is saved on the phone every day. Also share one to your Files, a flash drive or another phone now and then, in case this phone is lost.',
                style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.save_alt),
                label: const Text('Save a backup'),
                onPressed: () => guard(context, () => shareFile('pricecheck-backup-${localDate()}.json', shop.store.backupJson(), mime: 'application/json')),
              ),
              OutlinedButton.icon(icon: const Icon(Icons.restore), label: const Text('Restore'), onPressed: _restore),
            ]),
            const SizedBox(height: 32),
          ]),
        );
      },
    );
  }
}

class _QrCard extends StatelessWidget {
  const _QrCard({required this.data, required this.title, required this.sub});
  final String data, title, sub;
  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(8),
          child: BarcodeWidget(barcode: Barcode.qrCode(), data: data, width: 130, height: 130, drawText: false),
        ),
        const SizedBox(height: 6),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(sub, style: const TextStyle(fontSize: 12)),
      ]);
}
