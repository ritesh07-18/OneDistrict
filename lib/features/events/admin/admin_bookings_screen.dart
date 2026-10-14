import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';
import 'package:onedistrict/features/events/admin/admin_booking_detail_screen.dart';

/// Admin: bookings list with filters, search and tap → detail actions.
/// Pass [eventId] to scope to a single event.
class AdminBookingsScreen extends StatefulWidget {
  final String? eventId;

  const AdminBookingsScreen({super.key, this.eventId});

  @override
  State<AdminBookingsScreen> createState() => _AdminBookingsScreenState();
}

class _AdminBookingsScreenState extends State<AdminBookingsScreen> {
  bool _loading = true;
  List<Booking> _bookings = [];
  String? _bookingFilter;
  String? _paymentFilter;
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
      final bookings = await EventService.fetchAllBookings(
        eventId: widget.eventId,
        bookingStatus: _bookingFilter,
        paymentStatus: _paymentFilter,
        query: _search.trim().isEmpty ? null : _search.trim(),
      );
      if (!mounted) return;
      setState(() {
        _bookings = bookings;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not load bookings.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.eventId != null ? 'Event Bookings' : 'All Bookings'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
    children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by booking ID, name or mobile',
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _filterChip('All', _bookingFilter == null, () {
                  setState(() => _bookingFilter = null);
                  _load();
                }),
                _filterChip('Pending', _bookingFilter == 'pending', () {
                  setState(() => _bookingFilter = 'pending');
                  _load();
                }),
                _filterChip('Confirmed', _bookingFilter == 'confirmed', () {
                  setState(() => _bookingFilter = 'confirmed');
                  _load();
                }),
                _filterChip('Cancelled', _bookingFilter == 'cancelled', () {
                  setState(() => _bookingFilter = 'cancelled');
                  _load();
                }),
                const SizedBox(width: 10),
                _filterChip('Unpaid', _paymentFilter == 'pending', () {
                  setState(() => _paymentFilter = 'pending');
                  _load();
                }),
                _filterChip('Submitted', _paymentFilter == 'submitted', () {
                  setState(() => _paymentFilter = 'submitted');
                  _load();
                }),
                _filterChip('Verified', _paymentFilter == 'verified', () {
                  setState(() => _paymentFilter = 'verified');
                  _load();
                }),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? OneDistrictShimmerSkeleton.list()
                : _bookings.isEmpty
                    ? const Center(child: Text('No bookings match the current filters.'))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        itemCount: _bookings.length,
                        itemBuilder: (_, i) => _bookingCard(_bookings[i]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label, style: TextStyle(fontSize: 12)),
        selected: selected,
        onSelected: (_) => onTap(),
        backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(color: selected ? Colors.white : scheme.onSurface),
        showCheckmark: false,
      ),
    );
  }

  Widget _bookingCard(Booking b) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AdminBookingDetailScreen(bookingId: b.id)),
          );
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          b.bookingNo,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(status: b.bookingStatus),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${b.customerName}  ·  ${maskMobile(b.mobile)}',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                    Text(
                      '${b.totalTickets} ticket(s)  ·  ${formatINR(b.totalAmount)}  ·  pay: ${b.paymentStatus}',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}