import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pricecheck_core/server.dart';

// The built-in PDF fonts have no cedi sign (₵), so PDFs use the common "GH¢" spelling.
String _pdfText(String s) => s.replaceAll('₵', '¢');

String _date() {
  final d = DateTime.now();
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
}

/// Shelf price labels: 3 across, 8 down on A4, each with a scannable Code 128 barcode.
Future<Uint8List> labelsPdf(ShopSettings s, List<Product> products) async {
  final doc = pw.Document(title: 'Shelf labels');
  const perPage = 24;
  for (var i = 0; i < products.length; i += perPage) {
    final page = products.skip(i).take(perPage).toList();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
      build: (_) => pw.GridView(
        crossAxisCount: 3,
        childAspectRatio: 1.95,
        crossAxisSpacing: 4 * PdfPageFormat.mm,
        mainAxisSpacing: 4 * PdfPageFormat.mm,
        children: [for (final p in page) _label(s, p)],
      ),
    ));
  }
  return doc.save();
}

pw.Widget _label(ShopSettings s, Product p) => pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(6, 5, 6, 4),
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2), borderRadius: pw.BorderRadius.circular(4)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(_pdfText(s.shop).toUpperCase(), style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
        pw.Text(_pdfText(p.name), maxLines: 1, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        pw.Text(_pdfText(p.size.isEmpty ? ' ' : p.size), style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800)),
        pw.Text(_pdfText(formatMoney(s.currency, p.price)), style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold)),
        pw.Spacer(),
        pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: p.code, height: 18, drawText: false),
        pw.SizedBox(height: 2),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(p.code, style: const pw.TextStyle(fontSize: 6)),
          pw.Text(_date(), style: const pw.TextStyle(fontSize: 6)),
        ]),
      ]),
    );

String wifiQrData(ShopSettings s) {
  String esc(String v) => v.replaceAllMapped(RegExp(r'([\\;,:"])'), (m) => '\\${m[1]}');
  return 'WIFI:T:${s.wifiPass.isEmpty ? 'nopass' : 'WPA'};S:${esc(s.wifiName)};${s.wifiPass.isEmpty ? '' : 'P:${esc(s.wifiPass)};'};';
}

/// The poster for the shop entrance: join the Wi-Fi, then open the shop.
Future<Uint8List> posterPdf(ShopSettings s, String url) async {
  final doc = pw.Document(title: 'Customer poster');
  final teal = PdfColor.fromInt(0xFF0F766E);
  pw.Widget qr(String data, String title, String sub) => pw.Expanded(
        child: pw.Column(children: [
          pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: data, width: 190, height: 190),
          pw.SizedBox(height: 10),
          pw.Text(title, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(_pdfText(sub), textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 12)),
        ]),
      );
  final hasWifi = s.wifiName.isNotEmpty;
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(18 * PdfPageFormat.mm),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
      pw.Text(_pdfText(s.shop), style: const pw.TextStyle(fontSize: 16, color: PdfColors.grey700)),
      pw.SizedBox(height: 8),
      pw.Text('Shop with your phone', style: pw.TextStyle(fontSize: 38, fontWeight: pw.FontWeight.bold, color: teal)),
      pw.SizedBox(height: 10),
      pw.Text('See every price, add what you pick, and pay quickly at the counter.\nNo internet needed.',
          textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 15)),
      pw.SizedBox(height: 34),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        if (hasWifi) qr(wifiQrData(s), '1. Join our Wi-Fi', '${s.wifiName}${s.wifiPass.isEmpty ? '' : '\nPassword: ${s.wifiPass}'}'),
        if (hasWifi) pw.SizedBox(width: 30),
        qr(url, '${hasWifi ? '2. ' : ''}Open the shop', url),
      ]),
      pw.SizedBox(height: 34),
      pw.Container(
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFE6F4F2), borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('Have the PriceCheck app? Open it: it finds the shop by itself.', style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 4),
          pw.Text('If your phone says "This Wi-Fi has no internet", tap Stay connected.', style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 4),
          pw.Text('Then tap Add for each item, and I\'m ready to pay. Show your cart number at the counter.', style: const pw.TextStyle(fontSize: 12)),
        ]),
      ),
    ]),
  ));
  return doc.save();
}
