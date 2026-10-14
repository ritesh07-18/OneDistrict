import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/ticket_image_service.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';

/// Full-page digital ticket with a shareable QR. The whole ticket widget is
/// wrapped in a [RepaintBoundary] so it can be captured to PNG for sharing /
/// saving to gallery.
class DigitalTicketScreen extends StatelessWidget {
  final Ticket ticket;
  final GlobalKey _ticketKey = GlobalKey();

  DigitalTicketScreen({super.key, required this.ticket});

  Future<void> _share(BuildContext context) async {
    final ok = await TicketImageService.shareTicket(
      _ticketKey,
      note: 'Your ${ticket.event?.name ?? 'event'} ticket ${ticket.ticketNo} – show at venue entry.',
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not share the ticket. Please try again.')),
      );
    }
  }

  Future<void> _saveToGallery(BuildContext context) async {
    final ok = await TicketImageService.downloadTicketImage(_ticketKey);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), 
        content: Text(ok ? 'Ticket saved to your gallery' : 'Could not save the ticket image'),
      ),
    );
  }

  Future<void> _copyTicketNo(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: ticket.ticketNo));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Ticket number copied')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final event = ticket.event;
    final usable = ticket.isValidForEntry;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Digital Ticket'),
        actions: [
          IconButton(
            tooltip: 'Save to gallery',
            onPressed: () => _saveToGallery(context),
            icon: const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: 'Share ticket',
            onPressed: () => _share(context),
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  width: 360,
                  child: RepaintBoundary(
                    key: _ticketKey,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Ticket header strip
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF4F46E5), Color(0xFF2563EB)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ONEDISTRICT TICKET',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  event?.name ?? 'Event',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 4,
                                  children: [
                                    if (event != null && event.eventDate != null)
                                      _headerMeta(Icons.calendar_month_outlined, formatEventDate(event.eventDate!)),
                                    if (event != null && event.startTime != null)
                                      _headerMeta(Icons.schedule_outlined, formatTime(event.startTime)),
                                    if (event != null && event.venueDisplay.isNotEmpty)
                                      _headerMeta(Icons.location_on_outlined, event.venueDisplay),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _ticketLine(
                                  context,
                                  'TICKET NO',
                                  ticket.ticketNo,
                                  onTap: () => _copyTicketNo(context),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    formatINR(ticket.ticketTypePrice),
                                    style: const TextStyle(
                                      color: Color(0xFF111827),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    ticket.ticketTypeName,
                                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // QR block — always white so the code stays scannable.
                          // QR is only exposed once the booking is admin-confirmed.
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFFFF),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE5E7EB)),
                            ),
                            child: ticket.bookingConfirmed
                                ? QrImageView(
                                    data: ticket.qrValue,
                                    version: QrVersions.auto,
                                    size: 190,
                                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                                    backgroundColor: const Color(0xFFFFFFFF),
                                    eyeStyle: const QrEyeStyle(
                                      eyeShape: QrEyeShape.square,
                                      color: Color(0xFF111827),
                                    ),
                                    dataModuleStyle: const QrDataModuleStyle(
                                      dataModuleShape: QrDataModuleShape.square,
                                      color: Color(0xFF111827),
                                    ),
                                  )
                                : const QrPendingPlaceholder(
                                    size: 190,
                                    iconSize: 56,
                                    label: 'PENDING VERIFICATION',
                                  ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ticket.ticketNo,
                            style: const TextStyle(
                              color: Color(0xFF374151),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                            ),
                          ),
                          if (!ticket.bookingConfirmed)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                              child: Text(
                                'Your QR code will be activated once the admin verifies your payment.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF6B7280),
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          const SizedBox(height: 14),
                          // Perforation
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              children: List.generate(
                                40,
                                (_) => Expanded(
                                  child: Container(height: 1.5, color: const Color(0xFFE5E7EB)),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(flex: 3, child: _darkLabel('NAME', ticket.customerName)),
                                    Expanded(flex: 2, child: _darkLabel('BOOKING', ticket.bookingNo)),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        usable
                                            ? 'STATUS: VALID FOR ENTRY ✦ PRESENT THIS QR AT GATE'
                                            : 'STATUS: ${ticket.ticketStatus.toUpperCase()} — NOT VALID FOR ENTRY',
                                        style: TextStyle(
                                          color: usable ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Outside the RepaintBoundary so status chip is not baked into PNG.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  StatusChip(
                    status: ticket.ticketStatus,
                    icon: usable
                        ? Icons.verified
                        : (ticket.ticketStatus == 'used' ? Icons.check_circle : Icons.cancel),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      usable
                          ? 'Valid for one person. Scan once at the entry.'
                          : 'Entry not allowed with this ticket in its current state.',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerMeta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white70, size: 13),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _ticketLine(BuildContext context, String label, String value, {VoidCallback? onTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 2),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _darkLabel(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 3),
        Text(
          value.isEmpty ? '—' : value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF374151),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}