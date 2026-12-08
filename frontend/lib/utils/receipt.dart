import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'format.dart';

String _method(String? m) {
  switch (m) {
    case 'qris':
      return 'QRIS';
    case 'ovo':
      return 'OVO';
    case 'gopay':
      return 'GoPay';
    case 'transfer':
      return 'Transfer';
    default:
      return m ?? '-';
  }
}

String _table(Map<String, dynamic> o) {
  final name = ((o['table_name'] as String?) ?? '').trim();
  if (name.isEmpty || name == '-') return 'Tanpa nomor meja';
  return name.toLowerCase().startsWith('meja') ? name : 'Meja $name';
}

/// Mencetak struk pesanan (kertas roll 80 mm).
/// [detail] adalah respons GET /api/kasir/orders/:kind/:id.
Future<void> printReceipt(Map<String, dynamic> detail) async {
  final o = Map<String, dynamic>.from(detail['order'] as Map);
  final items = (detail['items'] as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  final code = '${o['code']}';
  final isRes = o['kind'] == 'reservation';

  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  const small = pw.TextStyle(fontSize: 8);

  pw.Widget kv(String k, String v, {bool strong = false}) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(k, style: strong ? bold : null),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(v, textAlign: pw.TextAlign.right, style: strong ? bold : null),
          ),
        ],
      );

  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, double.infinity,
          marginAll: 4 * PdfPageFormat.mm),
      build: (context) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Center(child: pw.Text('Kenneth Resto', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
          pw.Center(child: pw.Text('FastBooking', style: small)),
          pw.Divider(),
          kv('Kode', code),
          kv('Jenis', isRes ? 'Reservasi meja' : 'Datang langsung'),
          kv('Meja', _table(o)),
          if (isRes) kv('Jadwal', '${o['reservation_date']} ${o['reservation_time']}'),
          if (isRes) kv('Tamu', '${o['guest_count']} orang'),
          kv('Pelanggan', '${o['customer_name'] ?? '-'}'),
          kv('Dibuat', '${o['created_date']} ${o['created_time']}'),
          pw.Divider(),
          for (final i in items)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                kv('${i['quantity']} x ${i['name']}', rupiah((i['price'] as num) * (i['quantity'] as num))),
                if (((i['note'] as String?) ?? '').trim().isNotEmpty)
                  pw.Text('  ${i['note']}', style: small),
              ]),
            ),
          pw.Divider(),
          kv('Subtotal', rupiah(detail['subtotal'])),
          kv('Pajak dan layanan 15%', rupiah(detail['fee'])),
          kv('TOTAL', rupiah(o['total_amount']), strong: true),
          pw.Divider(),
          kv('Pembayaran', '${_method(o['payment_method'] as String?)}${o['paid_time'] == null ? '' : ' ${o['paid_time']}'}'),
          kv('Status', 'LUNAS'),
          pw.SizedBox(height: 8),
          pw.Center(child: pw.Text('Terima kasih', style: small)),
        ],
      ),
    ),
  );

  await Printing.layoutPdf(
    name: 'Struk-$code',
    onLayout: (format) async => doc.save(),
  );
}
