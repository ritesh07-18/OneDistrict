import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';

/// A Blinkit-style GST tax invoice for a grocery order. The selling prices on
/// the order are GST-INCLUSIVE, so the invoice breaks the tax out of each line
/// (it is never added on top of what the customer paid).
class GroceryInvoiceScreen extends StatefulWidget {
  final GroceryOrder order;
  const GroceryInvoiceScreen({super.key, required this.order});

  @override
  State<GroceryInvoiceScreen> createState() => _GroceryInvoiceScreenState();
}

class _GroceryInvoiceScreenState extends State<GroceryInvoiceScreen> {
  Map<String, dynamic> _seller = const {};
  bool _building = false;

  @override
  void initState() {
    super.initState();
    _loadSeller();
  }

  Future<void> _loadSeller() async {
    try {
      final profile =
          await GroceryService.fetchStoreInvoiceProfile(widget.order.storeId);
      if (mounted) setState(() => _seller = profile);
    } catch (_) {
      // Non-fatal: the invoice falls back to the store name on the order.
    }
  }

  String get _sellerName =>
      (_seller['name']?.toString().trim().isNotEmpty ?? false)
          ? _seller['name'].toString()
          : widget.order.storeName;

  double get _taxTotal {
    if (widget.order.taxTotal > 0) return widget.order.taxTotal;
    return widget.order.items.fold<double>(0, (s, it) => s + it.taxAmount);
  }

  Future<void> _share() async {
    setState(() => _building = true);
    try {
      final bytes = await _buildPdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: '${widget.order.orderNo.isEmpty ? 'invoice-${widget.order.id}' : widget.order.orderNo}.pdf',
      );
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  Future<void> _print() async {
    setState(() => _building = true);
    try {
      final bytes = await _buildPdf();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: widget.order.orderNo.isEmpty
            ? 'Invoice #${widget.order.id}'
            : widget.order.orderNo,
      );
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  static String _money(num v) => '\u20B9${v.toStringAsFixed(2)}';

  String _date(DateTime d) {
    final local = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}-${two(local.month)}-${local.year}';
  }

  Future<Uint8List> _buildPdf() async {
    final o = widget.order;
    final doc = pw.Document();
    final sellerName = _sellerName;
    final sellerAddr = _seller['location']?.toString() ?? '';
    final sellerPhone = _seller['phone']?.toString() ?? '';
    final sellerGstin = _seller['gstin']?.toString() ?? '';

    final rows = <List<String>>[];
    for (final it in o.items) {
      if (it.availability == 'unavailable' || it.availability == 'removed') {
        continue;
      }
      final qty = it.effectiveQty;
      final rate = it.effectivePrice;
      final line = rate * qty;
      final taxable = it.taxableValue > 0 ? it.taxableValue : line;
      final tax = it.taxAmount;
      final name = it.displayName.isNotEmpty ? it.displayName : it.productName;
      rows.add([
        name,
        it.hsnCode,
        qty.toString(),
        rate.toStringAsFixed(2),
        taxable.toStringAsFixed(2),
        '${it.gstRate.toStringAsFixed(it.gstRate == it.gstRate.roundToDouble() ? 0 : 1)}%  ${tax.toStringAsFixed(2)}',
        line.toStringAsFixed(2),
      ]);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('TAX INVOICE',
                        style: pw.TextStyle(
                            fontSize: 20, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 6),
                    pw.Text(sellerName,
                        style: pw.TextStyle(
                            fontSize: 13, fontWeight: pw.FontWeight.bold)),
                    if (sellerAddr.isNotEmpty)
                      pw.Text(sellerAddr, style: const pw.TextStyle(fontSize: 10)),
                    if (sellerPhone.isNotEmpty)
                      pw.Text('Phone: $sellerPhone',
                          style: const pw.TextStyle(fontSize: 10)),
                    if (sellerGstin.isNotEmpty)
                      pw.Text('GSTIN: $sellerGstin',
                          style: pw.TextStyle(
                              fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Invoice #: ${o.orderNo.isEmpty ? o.id : o.orderNo}',
                      style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('Date: ${_date(o.createdAt)}',
                      style: const pw.TextStyle(fontSize: 10)),
                  pw.Text(
                      'Payment: ${o.paymentMethod == 'cod' ? 'Cash on delivery' : o.paymentMethod.toUpperCase()}',
                      style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Billed To',
                    style: pw.TextStyle(
                        fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 2),
                pw.Text(o.customerName, style: const pw.TextStyle(fontSize: 10)),
                if (o.customerPhone.isNotEmpty)
                  pw.Text(o.customerPhone, style: const pw.TextStyle(fontSize: 10)),
                if (o.deliveryAddress.isNotEmpty)
                  pw.Text(o.deliveryAddress, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Item',
              'HSN',
              'Qty',
              'Rate',
              'Taxable',
              'GST',
              'Amount',
            ],
            data: rows,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            headerStyle: pw.TextStyle(
                fontSize: 9, fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
            },
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.SizedBox(
                width: 240,
                child: pw.Column(
                  children: [
                    _summaryRow('Item Total', _money(o.goodsTotal)),
                    if (o.discountTotal > 0)
                      _summaryRow('Discount', '-${_money(o.discountTotal)}'),
                    _summaryRow('Delivery Charge',
                        o.deliveryCharge == 0 ? 'FREE' : _money(o.deliveryCharge)),
                    pw.Divider(),
                    _summaryRow('Grand Total', _money(o.total), bold: true),
                    pw.SizedBox(height: 4),
                    _summaryRow('Included CGST',
                        _money(o.cgstTotal > 0 ? o.cgstTotal : _taxTotal / 2)),
                    _summaryRow('Included SGST',
                        _money(o.sgstTotal > 0 ? o.sgstTotal : _taxTotal / 2)),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'All prices are inclusive of GST. This is a computer-generated invoice.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    return doc.save();
  }

  pw.Widget _summaryRow(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
        fontSize: bold ? 11 : 10,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [pw.Text(label, style: style), pw.Text(value, style: style)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final o = widget.order;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_tax_invoice')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TAX INVOICE',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(_sellerName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                if ((_seller['location']?.toString() ?? '').isNotEmpty)
                  Text(_seller['location'].toString(), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                if ((_seller['gstin']?.toString() ?? '').isNotEmpty)
                  Text('GSTIN: ${_seller['gstin']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const Divider(height: 22),
                _kv(tr('order_id'), o.orderNo.isEmpty ? '#${o.id}' : o.orderNo),
                _kv(tr('od_invoice_date'), _date(o.createdAt)),
                _kv(tr('full_name'), o.customerName),
                if (o.deliveryAddress.isNotEmpty) _kv(tr('delivery_address'), o.deliveryAddress),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
              ],
            ),
            child: Column(
              children: [
                for (final it in o.items.where((e) =>
                    e.availability != 'unavailable' && e.availability != 'removed'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                it.displayName.isNotEmpty ? it.displayName : it.productName,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              '\u20B9${(it.effectivePrice * it.effectiveQty).toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Text(
                          '${it.effectiveQty} \u00d7 \u20B9${it.effectivePrice.toStringAsFixed(2)}'
                          '${it.hsnCode.isNotEmpty ? '  \u00b7  HSN ${it.hsnCode}' : ''}'
                          '${it.gstRate > 0 ? '  \u00b7  GST ${it.gstRate.toStringAsFixed(it.gstRate == it.gstRate.roundToDouble() ? 0 : 1)}%' : ''}',
                          style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 20),
                _row(tr('subtotal'), _money(o.goodsTotal)),
                if (o.discountTotal > 0) _row(tr('promo_discount'), '-${_money(o.discountTotal)}'),
                _row(tr('delivery'),
                    o.deliveryCharge == 0 ? tr('free') : _money(o.deliveryCharge)),
                const Divider(height: 20),
                _row(tr('total'), _money(o.total), bold: true, accent: true),
                if (_taxTotal > 0) ...[
                  const SizedBox(height: 6),
                  _row(tr('od_incl_cgst'),
                      _money(o.cgstTotal > 0 ? o.cgstTotal : _taxTotal / 2),
                      small: true),
                  _row(tr('od_incl_sgst'),
                      _money(o.sgstTotal > 0 ? o.sgstTotal : _taxTotal / 2),
                      small: true),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _building ? null : _print,
                  icon: const Icon(Icons.print_outlined),
                  label: Text(tr('od_print')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2563EB),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _building ? null : _share,
                  icon: _building
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.download_outlined),
                  label: Text(tr('od_download_pdf')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 110,
              child: Text(k, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            Expanded(
              child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );

  Widget _row(String k, String v,
      {bool bold = false, bool accent = false, bool small = false}) {
    final color = accent ? const Color(0xFF2563EB) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k,
              style: TextStyle(
                  fontSize: small ? 12 : 13,
                  color: small ? Colors.grey : null,
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text(v,
              style: TextStyle(
                  fontSize: small ? 12 : 13,
                  color: color ?? (small ? Colors.grey : null),
                  fontWeight: bold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }
}
