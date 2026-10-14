import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';

/// Admin: entry QR scanner. Scans a ticket QR, looks it up (optionally locked
/// to one event) and redeems it atomically — double-scan safe in the DB.
///
/// On web the camera plugin is unavailable, so admins get a manual ticket-code
/// entry panel that runs the exact same lookup/redeem flow.
class AdminQrScannerScreen extends StatefulWidget {
  const AdminQrScannerScreen({super.key});

  @override
  State<AdminQrScannerScreen> createState() => _AdminQrScannerScreenState();
}

class _AdminQrScannerScreenState extends State<AdminQrScannerScreen> {
  final MobileScannerController? _controller = kIsWeb
      ? null
      : MobileScannerController(
          detectionSpeed: DetectionSpeed.noDuplicates,
          formats: [BarcodeFormat.qrCode],
        );

  final TextEditingController _manualCtrl = TextEditingController();

  List<Event> _events = [];
  String _selectedEventId = '';
  bool _loadingEvents = true;
  bool _processing = false;
  ScanTicketResult? _result;
  bool _marking = false;
  String _lastQr = '';

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    setState(() => _loadingEvents = true);
    try {
      final events = await EventService.fetchActiveEvents();
      if (!mounted) return;
      setState(() {
        _events = events;
        _loadingEvents = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing || capture.barcodes.isEmpty) return;
    final value = capture.barcodes.first.rawValue;
    if (value == null || value.isEmpty || value == _lastQr && _result != null) return;
    _lastQr = value;
    setState(() {
      _processing = true;
      _result = null;
    });
    await _lookup(value);
  }

  Future<void> _lookup(String value) async {
    try {
      final res = await EventService.lookupQr(value, eventId: _selectedEventId.isEmpty ? null : _selectedEventId);
      if (!mounted) return;
      setState(() => _result = res);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _result = const ScanTicketResult(
          result: 'invalid',
          message: 'Could not reach the server. Check your connection.',
        );
      });
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _redeem() async {
    final r = _result;
    if (r == null || r.ticket == null || _marking) return;
    setState(() => _marking = true);
    try {
      final res = await EventService.markTicketUsed(r.ticket!.id);
      if (!mounted) return;
      setState(() => _result = res);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not redeem the ticket.')),
      );
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  void _reset() {
    setState(() {
      _result = null;
      _lastQr = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = _result;
    final canMark = r != null && r.result == 'active' && r.ticket != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Ticket')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _loadingEvents
                      ? const OneDistrictThreeDotLoader()
                      : DropdownButtonFormField<String>(
                          initialValue: _selectedEventId,
                          decoration: const InputDecoration(
                            labelText: 'Event (verify against)',
                            prefixIcon: Icon(Icons.event),
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem(value: '', child: Text('Any event')),
                            for (final e in _events)
                              DropdownMenuItem(value: e.id, child: Text(e.name, overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _selectedEventId = v ?? '';
                              _result = null;
                              _lastQr = '';
                            });
                          },
                        ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                if (kIsWeb)
                  _ManualEntryPanel(
                    controller: _manualCtrl,
                    processing: _processing,
                    onLookup: (value) async {
                      if (_processing || value.trim().isEmpty) return;
                      setState(() {
                        _processing = true;
                        _result = null;
                      });
                      await _lookup(value.trim());
                    },
                  )
                else
                  Builder(builder: (context) {
                    final ctrl = _controller;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: ctrl,
                          onDetect: _onDetect,
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Material(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                            child: IconButton(
                              onPressed: () => ctrl?.toggleTorch(),
                              icon: const Icon(Icons.flash_on, color: Colors.white),
                              tooltip: 'Torch',
                            ),
                          ),
                        ),
                        Center(
                          child: Container(
                            width: 220,
                            height: 220,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white, width: 3),
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: scheme.surface,
              child: _result == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.qr_code_scanner, size: 44, color: scheme.onSurfaceVariant),
                        const SizedBox(height: 10),
                        const Text(
                          'Point the camera at the ticket QR code',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'One ticket per scan. Entry is counted instantly.',
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    )
                  : _resultPanel(context, r!, canMark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultPanel(BuildContext context, ScanTicketResult r, bool canMark) {
    final scheme = Theme.of(context).colorScheme;
    final (Color, IconData) paint = _paint(r.result);
    final ticket = r.ticket;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(paint.$2, color: paint.$1, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                r.message.isEmpty ? _titleFor(r.result) : r.message,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: paint.$1,
                ),
              ),
            ),
          ],
        ),
        if (ticket != null) ...[
          const SizedBox(height: 10),
          Text(
            '${ticket.ticketNo}  ·  ${ticket.ticketTypeName}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (ticket.event != null)
            Text(
              '${ticket.event!.name}  ·  ${ticket.event!.venueDisplay}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          Text(
            'Booked for ${ticket.customerName}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          if (r.usedAt != null)
            Text('Used at ${formatDateTime(r.usedAt)}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            if (canMark)
              Expanded(
                child: FilledButton.icon(
                  onPressed: _marking ? null : _redeem,
                  icon: _marking
                      ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(dotSize: 5, color: Colors.white))
                      : const Icon(Icons.how_to_reg),
                  label: Text(_marking ? 'Marking…' : 'MARK AS ENTERED'),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                ),
              )
            else
              StatusChip(status: r.result),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.refresh),
                label: const Text('Scan next ticket'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  (Color, IconData) _paint(String result) {
    switch (result) {
      case 'active':
        return (AppColors.statusFulfilled(context), Icons.check_circle);
      case 'booking_not_confirmed':
        return (AppColors.statusPending(context), Icons.hourglass_top);
      case 'accepted':
        return (AppColors.statusFulfilled(context), Icons.check_circle);
      case 'already_used':
        return (AppColors.statusReviewed(context), Icons.history);
      case 'cancelled':
      case 'refunded':
        return (AppColors.statusReviewed(context), Icons.history_toggle_off);
      case 'wrong_event':
        return (AppColors.statusCancelled(context), Icons.not_interested);
      case 'invalid':
        return (AppColors.statusCancelled(context), Icons.error_outline);
      default:
        return (AppColors.statusCancelled(context), Icons.cancel);
    }
  }

  String _titleFor(String result) {
    switch (result) {
      case 'accepted':
        return 'Entry approved!';
      case 'active':
        return 'Valid ticket — confirm entry.';
      case 'booking_not_confirmed':
        return 'Payment not verified. Booking is pending.';
      case 'already_used':
        return 'This ticket was already used.';
      case 'cancelled':
        return 'Ticket was cancelled.';
      case 'refunded':
        return 'Ticket was refunded.';
      case 'wrong_event':
        return 'Ticket is for a different event.';
      default:
        return 'Ticket could not be verified.';
    }
  }
}

/// Web fallback: the ticket code (last part of the QR string) is typed in
/// manually since the camera scanner is Android/iOS only.
class _ManualEntryPanel extends StatelessWidget {
  final TextEditingController controller;
  final bool processing;
  final ValueChanged<String> onLookup;

  const _ManualEntryPanel({
    required this.controller,
    required this.processing,
    required this.onLookup,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.qr_code_2, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            'Camera scanner is available on the Android app.\nEnter the ticket code to verify.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            enabled: !processing,
            textAlign: TextAlign.center,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: InputDecoration(
              hintText: 'Ticket code',
              filled: true,
              fillColor: scheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onSubmitted: (v) => onLookup(v),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: processing
                ? null
                : () => onLookup(controller.text),
            icon: processing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: OneDistrictThreeDotLoader(dotSize: 5, color: Colors.white),
                  )
                : const Icon(Icons.verified_user),
            label: Text(processing ? 'Checking…' : 'VERIFY TICKET'),
          ),
        ],
      ),
    );
  }
}