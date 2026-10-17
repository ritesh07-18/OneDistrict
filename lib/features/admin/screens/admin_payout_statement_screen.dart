import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';

/// Printable settlement statement for a single store payout: the payout header,
/// the order lines that make it up, and the payable totals.
class AdminPayoutStatementScreen extends StatefulWidget {
  final Map<String, dynamic> payout;
  const AdminPayoutStatementScreen({super.key, required this.payout});

  @override
  State<AdminPayoutStatementScreen> createState() =>
      _AdminPayoutStatementScreenState();
}

class _AdminPayoutStatementScreenState
    extends State<AdminPayoutStatementScreen> {
  bool _loading = true;
  bool _building = false;
  String _error = '';
  List _entries = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  int? get _payoutId => (widget.payout['id'] as num?)?.toInt();

  Future<void> _load() async {
    final id = _payoutId;
    if (id == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final rows = await GroceryService.fetchPayoutEntries(id);
      if (!mounted) return;
      setState(() {
        _entries = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Map<String, dynamic> get _p => widget.payout;

  String _money(dynamic v) {
    final n = (v as num?) ?? 0;
    return '\u20B9${n.toStringAsFixed(2)}';
  }

  String _date(dynamic v) {
    if (v == null) return '';
    final s = v.toString();
    if (s.length >= 10 && s[4] == '-' && s[7] == '-') {
      final y = s.substring(0, 4), m = s.substring(5, 7), d = s.substring(8, 10);
      return '$d-$m-$y';
    }
    return s;
  }

  String _stamp(dynamic v) {
    if (v == null) return '\u2014';
    final local = DateTime.tryParse(v.toString())?.toLocal();
    if (local == null) return _date(v);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}-${two(local.month)}-${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String get _storeName => (_p['store_name'] ?? 'Store').toString();

  Future<Uint8List> _buildPdf() async {
    final doc = pw.Document();
    final rows = <List<String>>[
      for (final e in _entries)
        [
          (e['order_no'] ?? '#${e['order_id']}').toString(),
          _date(e['created_at']),
          _money(e['product_collected']),
          _money(e['store_goods_share']),
        ],
    ];
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('STORE PAYOUT STATEMENT',
                      style: pw.TextStyle(
                          fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 6),
                  pw.Text(_storeName,
                      style: pw.TextStyle(
                          fontSize: 13, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Payout #${_p['id']}',
                      style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                      'Period: ${_date(_p['period_start'])} - ${_date(_p['period_end'])}',
                      style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('Scheduled: ${_date(_p['scheduled_payout_date'])}',
                      style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('Status: ${(_p['status'] ?? '').toString().toUpperCase()}',
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: const ['Order', 'Date', 'Goods', 'Store Share'],
            data: rows.isEmpty
                ? const [
                    ['—', '—', '—', '—']
                  ]
                : rows,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            headerStyle:
                pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey200),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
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
                    _pdfRow('Orders', '${_p['order_count'] ?? _entries.length}'),
                    _pdfRow('Goods Amount', _money(_p['goods_amount'])),
                    _pdfRow('Adjustment', _money(_p['adjustment'])),
                    pw.Divider(),
                    _pdfRow('Payable', _money(_p['total_amount']), bold: true),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text('Approved: ${_stamp(_p['approved_at'])}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.Text('Paid: ${_stamp(_p['paid_at'])}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          if ((_p['notes'] ?? '').toString().isNotEmpty)
            pw.Text('Notes: ${_p['notes']}',
                style:
                    const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        ],
      ),
    );
    return doc.save();
  }

  pw.Widget _pdfRow(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
        fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [pw.Text(label, style: style), pw.Text(value, style: style)],
      ),
    );
  }

  Future<void> _print() async {
    setState(() => _building = true);
    try {
      final bytes = await _buildPdf();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'Payout ${widget.payout['id']}',
      );
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  Future<void> _share() async {
    setState(() => _building = true);
    try {
      final bytes = await _buildPdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'store-payout-${widget.payout['id']}.pdf',
      );
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('Payout Statement'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Print',
            onPressed: _building ? null : _print,
            icon: const Icon(Icons.print_outlined),
          ),
          IconButton(
            tooltip: 'Share',
            onPressed: _building ? null : _share,
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_storeName,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('Payout #${_p['id']}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              const SizedBox(height: 12),
              _kv('Period',
                  '${_date(_p['period_start'])}  →  ${_date(_p['period_end'])}'),
              _kv('Scheduled payout', _date(_p['scheduled_payout_date'])),
              _kv('Status', (_p['status'] ?? '').toString().toUpperCase()),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Orders',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (_error.isNotEmpty)
                Text(_error, style: const TextStyle(color: Colors.grey))
              else if (_entries.isEmpty)
                Text('No order lines linked to this payout.',
                    style: TextStyle(color: Colors.grey[600]))
              else
                for (final e in _entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  (e['order_no'] ??
                                          '#${e['order_id']}')
                                      .toString(),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(_date(e['created_at']),
                                  style: TextStyle(
                                      fontSize: 11.5, color: Colors.grey[600])),
                            ],
                          ),
                        ),
                        Text(_money(e['store_goods_share']),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Totals',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _kv('Orders', '${_p['order_count'] ?? _entries.length}'),
              _kv('Goods amount', _money(_p['goods_amount'])),
              _kv('Adjustment', _money(_p['adjustment'])),
              const Divider(),
              _kv('Payable', _money(_p['total_amount']), bold: true),
              const SizedBox(height: 8),
              _kv('Approved', _stamp(_p['approved_at'])),
              _kv('Paid', _stamp(_p['paid_at'])),
              if ((_p['notes'] ?? '').toString().isNotEmpty)
                _kv('Notes', _p['notes'].toString()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(k, style: TextStyle(color: Colors.grey[600])),
            ),
            Expanded(
              child: Text(v,
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
            ),
          ],
        ),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
          ],
        ),
        child: child,
      );
}
