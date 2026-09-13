import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_colors.dart';
import '../models/event_models.dart';
import '../services/event_service.dart';
import '../widgets/event_widgets.dart';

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
        const SnackBar(content: Text('Could not load tickets.')),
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
                ? const Center(child: CircularProgressIndicator())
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
    final isUsed = t.ticketStatus == 'used';
    final isConfirmed = t.bookingConfirmed;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: SizedBox(
          width: 42,
          height: 42,
          child: QrImageView(
            data: t.qrValue,
            version: QrVersions.auto,
            size: 42,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square),
            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square),
          ),
        ),
        title: Text(
          t.ticketNo,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.onSurface),
        ),
        subtitle: Text(
          '${t.ticketTypeName}  ·  ${t.customerName}  ·  booking ${t.bookingNo}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusChip(
              status: t.ticketStatus,
              icon: isActive && isConfirmed ? Icons.verified : null,
            ),
            const SizedBox(width: 4),
            Icon(
              isUsed ? Icons.door_front_door : (isActive ? Icons.check_circle : Icons.cancel),
              color: isUsed ? AppColors.info : (isActive ? AppColors.success : AppColors.danger),
              size: 18,
            ),
          ],
        ),
        onTap: () => _showDetail(t),
      ),
    );
  }

  void _showDetail(Ticket t) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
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
                  Text('Used ${formatDateTime(t.usedAt)}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }
}