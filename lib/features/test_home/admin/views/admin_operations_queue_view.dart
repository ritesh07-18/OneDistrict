import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_booking_details_drawer.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminOperationsQueueView extends StatefulWidget {
  const AdminOperationsQueueView({super.key});

  @override
  State<AdminOperationsQueueView> createState() => _AdminOperationsQueueViewState();
}

class _AdminOperationsQueueViewState extends State<AdminOperationsQueueView> {
  int _selectedQueue = 0;
  final _store = TestHomeStore.instance;

  final List<Map<String, dynamic>> _queues = [
    {'name': 'New Requests', 'key': 'awaiting_approval', 'icon': Icons.fiber_new_rounded},
    {'name': 'Approval Pending', 'key': 'awaiting_approval', 'icon': Icons.pending_actions_rounded},
    {'name': 'Assignment Pending', 'key': 'approved', 'icon': Icons.person_add_alt_1_rounded},
    {'name': 'Today\'s Visits', 'key': 'electrician_assigned', 'icon': Icons.today_rounded},
    {'name': 'Active Jobs', 'key': 'in_progress', 'icon': Icons.engineering_rounded},
    {'name': 'Quotation Review', 'key': 'quotation_submitted', 'icon': Icons.request_quote_rounded},
    {'name': 'Customer Decision', 'key': 'awaiting_customer_approval', 'icon': Icons.mark_chat_unread_rounded},
    {'name': 'Material Approval', 'key': 'materials_pending', 'icon': Icons.inventory_2_rounded},
    {'name': 'Completion Review', 'key': 'completion_pending', 'icon': Icons.verified_rounded},
    {'name': 'Completed', 'key': 'completed', 'icon': Icons.check_circle_rounded},
    {'name': 'Cancelled / Rejected', 'key': 'cancelled', 'icon': Icons.cancel_rounded},
  ];

  List<TestBookingItem> _getQueueBookings(String queueKey) {
    final cleanKey = queueKey.toLowerCase();
    return _store.bookings.where((b) {
      final status = b.status.toLowerCase();
      if (cleanKey == 'awaiting_approval') {
        return status == 'awaiting_approval' || status == 'booking requested' || status == 'pending';
      }
      if (cleanKey == 'approved') {
        return (status == 'approved' || status == 'payment confirmed') && b.assignedProfessional == null;
      }
      if (cleanKey == 'electrician_assigned') {
        return status == 'electrician_assigned' || status == 'professional assigned' || status == 'on_the_way';
      }
      if (cleanKey == 'in_progress') {
        return status == 'in_progress' || status == 'inspection_in_progress' || status == 'service in progress' || status == 'work_confirmed';
      }
      if (cleanKey == 'quotation_submitted') {
        return status == 'quotation_submitted' || status == 'quotation pending';
      }
      if (cleanKey == 'cancelled') {
        return status == 'cancelled' || status == 'rejected';
      }
      return status == cleanKey;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final currentQueue = _queues[_selectedQueue];
        final queueBookings = _getQueueBookings(currentQueue['key']);

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Queue Header & Priority Indicators
            const Text(
              'Real-Time Operational Queues',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
            ),
            const SizedBox(height: 4),
            const Text(
              'Bookings automatically route between operational queues as work progresses',
              style: TextStyle(fontSize: 12, color: TestColors.textMuted),
            ),
            const SizedBox(height: 16),

            // Queue Horizontal Selector Chips
            SizedBox(
              height: 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _queues.length,
                itemBuilder: (context, idx) {
                  final q = _queues[idx];
                  final active = idx == _selectedQueue;
                  final count = _getQueueBookings(q['key']).length;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: active,
                      onSelected: (val) {
                        if (val) setState(() => _selectedQueue = idx);
                      },
                      selectedColor: TestColors.navy,
                      backgroundColor: TestColors.white,
                      elevation: active ? 2 : 0,
                      avatar: Icon(q['icon'] as IconData, size: 16, color: active ? Colors.white : TestColors.navy),
                      label: Text('${q['name']} ($count)'),
                      labelStyle: TextStyle(
                        color: active ? Colors.white : TestColors.black,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                      side: const BorderSide(color: TestColors.cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),

            // Queue Bookings List / Empty State
            if (queueBookings.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: TestColors.cardBorder),
                ),
                child: Column(
                  children: [
                    Icon(currentQueue['icon'] as IconData, size: 48, color: TestColors.textMuted),
                    const SizedBox(height: 12),
                    Text(
                      'No bookings currently in "${currentQueue['name']}"',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: TestColors.black),
                    ),
                  ],
                ),
              )
            else
              ...queueBookings.map((b) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                      boxShadow: TestDecorations.cardShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: TestColors.navy.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.flash_on_rounded, color: TestColors.navy, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    b.serviceName,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.black),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: TestColors.background, borderRadius: BorderRadius.circular(4)),
                                    child: Text(b.categoryName, style: const TextStyle(fontSize: 10, color: TestColors.textMuted, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text('Booking ID: ${b.id} • ${b.address}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                              Text('Slot: ${b.timeSlot} • Payable: ₹${b.price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: TestColors.navy)),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => AdminBookingDetailsDrawer(bookingId: b.id),
                            );
                          },
                          icon: const Icon(Icons.manage_history_rounded, size: 16),
                          label: const Text('Manage', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                  )),
          ],
        );
      },
    );
  }
}
