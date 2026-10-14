import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';

/// Admin: all tickets with search. Pass [eventId] to scope to a single event.
/// Entry status shown per ticket. Tap shows minimal detail (ticket no + status).
class AdminTicketsScreen extends StatefulWidget {
  final String? eventId;

  const AdminTicketsScreen({super.key, this.eventId});

  @override
  State<AdminTicketsScreen> createState() => _AdminTicketsScreenState();
}

class _AdminTicketsScreenState extends State<AdminTicketsScreen> {
  bool _loading = true;
  List<Ticket> _tickets = [];
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final tickets = await EventService.fetchAllTickets(
        eventId: widget.eventId,
        query: _search.trim().isEmpty ? null : _search.trim(),
      );
      if (!mounted) return;
      setState(() {
        _tickets = tickets;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not load tickets.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.eventId != null ? 'Event Tickets' : 'All Tickets'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by ticket no or booking ID',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _search = '');
                          _load();
                        },
                      )
                    : null,
              ),
              onSubmitted: (v) {
                setState(() => _search = v);
                _load();
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? OneDistrictShimmerSkeleton.list()
                : _tickets.isEmpty
                    ? const Center(child: Text('No tickets found.'))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        itemCount: _tickets.length,
                        itemBuilder: (_, i) => _ticketCard(_tickets[i]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _ticketCard(Ticket t) {
    final scheme = Theme.of(context).colorScheme;
    final isActive = t.ticketStatus == 'active';
    final isConfirmed = t.bookingConfirmed;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetail(t),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: t.bookingConfirmed
                      ? QrImageView(
                          data: t.qrValue,
                          version: QrVersions.auto,
                          size: 42,
                          padding: const EdgeInsets.all(2),
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square),
                          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square),
                        )
                      : const QrPendingPlaceholder(size: 42, iconSize: 20, label: 'VERIFY'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 18,
                      child: Text(
                        t.ticketNo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.onSurface),
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: 16,
                      child: Text(
                        '${t.ticketTypeName}  ·  ${t.customerName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ),
                    SizedBox(
                      height: 15,
                      child: Text(
                        'Booking ${t.bookingNo}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(
                status: t.ticketStatus,
                icon: isActive && isConfirmed ? Icons.verified : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetail(Ticket t) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: SizedBox(
                  width: 140,
                  height: 140,
                  child: QrImageView(
                    data: t.qrValue,
                    version: QrVersions.auto,
                    size: 140,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square),
                    dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(t.ticketNo, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${t.ticketTypeName}  ·  ${formatINR(t.ticketTypePrice)}'),
              Text('Booking: ${t.bookingNo}  ·  Status: ${t.bookingStatus}'),
              const SizedBox(height: 8),
              Row(
                children: [
                  StatusChip(status: t.ticketStatus),
                  const SizedBox(width: 10),
                  if (t.usedAt != null)
                    Flexible(
                      child: Text(
                        'Used ${formatDateTime(t.usedAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}