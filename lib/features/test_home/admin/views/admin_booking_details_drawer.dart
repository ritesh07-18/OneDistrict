import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminBookingDetailsDrawer extends StatefulWidget {
  final String bookingId;

  const AdminBookingDetailsDrawer({super.key, required this.bookingId});

  @override
  State<AdminBookingDetailsDrawer> createState() => _AdminBookingDetailsDrawerState();
}

class _AdminBookingDetailsDrawerState extends State<AdminBookingDetailsDrawer> {
  int _selectedTab = 0;
  final _store = TestHomeStore.instance;

  final List<String> _tabs = [
    'Overview',
    'Customer',
    'Service',
    'Assignment',
    'Inspection',
    'Quotation',
    'Materials',
    'Payments',
    'Activity Log',
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final booking = _store.getBookingById(widget.bookingId) ??
            TestBookingItem(
              id: widget.bookingId,
              serviceName: 'Service Visit',
              categoryName: 'Electrician',
              imageUrl: '',
              bookingDate: DateTime.now(),
              timeSlot: '10:00 AM - 12:00 PM',
              address: 'Civil Lines, Central District',
              price: 99.0,
              status: 'awaiting_approval',
            );

        return Container(
          height: MediaQuery.of(context).size.height * 0.88,
          decoration: const BoxDecoration(
            color: TestColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drawer Top Navigation Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: TestColors.navy.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.description_rounded, color: TestColors.navy, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Booking #${booking.id}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: TestColors.black)),
                      Text('${booking.categoryName} • ${booking.serviceName}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 16),

              // 9 Tabs Segmented Selector
              SizedBox(
                height: 38,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _tabs.length,
                  itemBuilder: (ctx, i) {
                    final active = i == _selectedTab;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: active,
                        onSelected: (val) {
                          if (val) setState(() => _selectedTab = i);
                        },
                        selectedColor: TestColors.navy,
                        backgroundColor: TestColors.background,
                        label: Text(_tabs[i]),
                        labelStyle: TextStyle(
                          color: active ? Colors.white : TestColors.black,
                          fontSize: 11,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        ),
                        side: const BorderSide(color: TestColors.cardBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Tab View Pages
              Expanded(
                child: SingleChildScrollView(
                  child: _buildTabView(booking),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabView(TestBookingItem booking) {
    switch (_selectedTab) {
      case 0:
        return _buildOverviewTab(booking);
      case 1:
        return _buildCustomerTab(booking);
      case 2:
        return _buildServiceTab(booking);
      case 3:
        return _buildAssignmentTab(booking);
      case 4:
        return _buildInspectionTab(booking);
      case 5:
        return _buildQuotationTab(booking);
      case 6:
        return _buildMaterialsTab(booking);
      case 7:
        return _buildPaymentsTab(booking);
      case 8:
        return _buildActivityLogTab(booking);
      default:
        return _buildOverviewTab(booking);
    }
  }

  Widget _buildOverviewTab(TestBookingItem booking) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Current Status:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(6)),
              child: Text(booking.status.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Service Address: ${booking.address}', style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text('Preferred Slot: ${booking.timeSlot}', style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text('Payable Amount: ₹${booking.price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: TestColors.navy)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  _store.updateBookingStatus(booking.id, 'rejected', adminUser: 'Founder Admin');
                  Navigator.pop(context);
                },
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Reject Booking'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  _store.updateBookingStatus(booking.id, 'approved', adminUser: 'Founder Admin');
                  if (booking.assignedProfessional == null && _store.professionals.isNotEmpty) {
                    _store.assignProfessional(booking.id, _store.professionals.first, adminUser: 'Founder Admin');
                  }
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                child: const Text('Approve & Assign'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCustomerTab(TestBookingItem booking) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Customer Contact Profile', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 10),
        Text('Name: OneDistrict Customer', style: const TextStyle(fontSize: 12)),
        Text('Phone: +91 98765 43210', style: const TextStyle(fontSize: 12)),
        Text('Service Locality: ${booking.address}', style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildServiceTab(TestBookingItem booking) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Category: ${booking.categoryName}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        Text('Service: ${booking.serviceName}', style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 12),
        if (booking.answers.isNotEmpty) ...[
          const Text('Customer Category Responses:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          const SizedBox(height: 6),
          ...booking.answers.entries.map((e) => Text('• ${e.key}: ${e.value}', style: const TextStyle(fontSize: 11))),
        ],
      ],
    );
  }

  Widget _buildAssignmentTab(TestBookingItem booking) {
    final partners = _store.professionals;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Professional Skill Matching Engine', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 10),
        Text('Currently Assigned: ${booking.assignedProfessional?.name ?? "None"}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: TestColors.navy)),
        const SizedBox(height: 12),
        const Text('Suggested Local Partners:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ...partners.map((pro) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: TestColors.background, borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pro.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                  Text('${pro.specialization} • ★ ${pro.rating}', style: const TextStyle(fontSize: 10.5, color: TestColors.textMuted)),
                ],
              ),
              ElevatedButton(
                onPressed: () {
                  _store.assignProfessional(booking.id, pro);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                child: const Text('Assign', style: TextStyle(fontSize: 10)),
              ),
            ],
          ),
        )),
      ],
    );
  }

  Widget _buildInspectionTab(TestBookingItem booking) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Inspection Diagnostics', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Text('Inspection Fee: ₹${booking.inspectionFee.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12)),
        Text('Inspection Notes: ${booking.inspectionNotes ?? "No notes recorded yet."}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
      ],
    );
  }

  Widget _buildQuotationTab(TestBookingItem booking) {
    final q = booking.quotation;
    if (q == null) return const Text('No quotation generated yet.', style: TextStyle(color: TestColors.textMuted));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quotation #${q.quotationId}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        Text('Status: ${q.status}', style: const TextStyle(fontSize: 12, color: TestColors.navy, fontWeight: FontWeight.bold)),
        const Divider(height: 16),
        ...q.items.map((item) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(item.title, style: const TextStyle(fontSize: 12)),
            Text('₹${item.cost.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        )),
        const Divider(height: 16),
        Text('Grand Total: ₹${q.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TestColors.navy)),
      ],
    );
  }

  Widget _buildMaterialsTab(TestBookingItem booking) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Material Procurement Preference: ${booking.procurementChoice == "customer_provided" ? "Customer Provided" : "Electrician Arranged"}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        const SizedBox(height: 10),
        if (booking.materials.isEmpty)
          const Text('No additional materials requested.', style: TextStyle(color: TestColors.textMuted))
        else
          ...booking.materials.map((m) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${m.itemName} (${m.quantity}x)', style: const TextStyle(fontSize: 12)),
              Text('₹${m.estimatedCost.toStringAsFixed(0)} • ${m.status.toUpperCase()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          )),
      ],
    );
  }

  Widget _buildPaymentsTab(TestBookingItem booking) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Payments & Gateway Ledger', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Text('Inspection Fee Payment: ${booking.paymentStatus.toUpperCase()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: TestColors.navy)),
        Text('Gateway Provider: Razorpay (Verified Server-Side)', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
      ],
    );
  }

  Widget _buildActivityLogTab(TestBookingItem booking) {
    final logs = _store.activityLogs.where((l) => l.relatedRecordId == booking.id).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Booking Activity Audit Log', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        if (logs.isEmpty)
          const Text('No activity logged for this booking yet.', style: TextStyle(color: TestColors.textMuted))
        else
          ...logs.map((l) => Text('• ${l.action} by ${l.adminUser}: ${l.details}', style: const TextStyle(fontSize: 11))),
      ],
    );
  }
}
