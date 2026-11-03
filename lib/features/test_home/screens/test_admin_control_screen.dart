import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAdminControlScreen extends StatefulWidget {
  const TestAdminControlScreen({super.key});

  @override
  State<TestAdminControlScreen> createState() => _TestAdminControlScreenState();
}

class _TestAdminControlScreenState extends State<TestAdminControlScreen> {
  int _selectedTab = 0; // 0 = All Bookings, 1 = Professionals, 2 = Quotations
  final _store = TestHomeStore.instance;

  void _showAssignProfessionalSheet(BuildContext context, TestBookingItem booking) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.badge_rounded, color: TestColors.navy, size: 24),
                const SizedBox(width: 10),
                Text(
                  'Assign Professional for ${booking.id}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black),
                ),
                const Spacer(),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
              ],
            ),
            const Divider(height: 16),
            const Text('Select Verified Professional:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ..._store.professionals.map(
              (pro) => ListTile(
                leading: CircleAvatar(
                  backgroundImage: NetworkImage(pro.avatarUrl),
                ),
                title: Text(pro.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text('${pro.specialization} • Rating: ${pro.rating}', style: const TextStyle(fontSize: 11)),
                trailing: ElevatedButton(
                  onPressed: () {
                    _store.assignProfessional(booking.id, pro);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Assigned ${pro.name} to ${booking.id}!'),
                        backgroundColor: TestColors.navy,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TestColors.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Assign', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final bookings = _store.bookings;
        final professionals = _store.professionals;
        final quotations = bookings
            .where((b) => b.quotation != null)
            .map((b) => b.quotation!)
            .toList();

        return Scaffold(
          backgroundColor: TestColors.background,
          appBar: AppBar(
            backgroundColor: TestColors.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OneDistrict Admin Control Portal',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                Text(
                  'Managed Home Services Operations Dashboard',
                  style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              // Admin Subtabs
              Container(
                color: TestColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selectedTab == 0 ? Colors.white : Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Bookings (${bookings.length})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _selectedTab == 0 ? TestColors.navy : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selectedTab == 1 ? Colors.white : Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Partners (${professionals.length})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _selectedTab == 1 ? TestColors.navy : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 2),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selectedTab == 2 ? Colors.white : Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Quotations (${quotations.length})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _selectedTab == 2 ? TestColors.navy : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Subtab Content
              Expanded(
                child: _selectedTab == 0
                    ? _buildBookingsTab(bookings)
                    : _selectedTab == 1
                        ? _buildProfessionalsTab(professionals)
                        : _buildQuotationsTab(quotations),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBookingsTab(List<TestBookingItem> bookings) {
    if (bookings.isEmpty) {
      return const Center(child: Text('No bookings in system', style: TextStyle(color: TestColors.textMuted)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: bookings.length,
      itemBuilder: (context, index) {
        final b = bookings[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TestColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TestColors.cardBorder),
            boxShadow: TestDecorations.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(b.id, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: TestColors.navy)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '• ${b.serviceName}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TestColors.black),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(6)),
                    child: Text(b.status.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Address: ${b.address}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
              Text(
                'Partner: ${b.assignedProfessional?.name ?? "Unassigned"}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: TestColors.black),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Price: ₹${b.price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, color: TestColors.navy)),
                  ElevatedButton(
                    onPressed: () => _showAssignProfessionalSheet(context, b),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TestColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Reassign Partner', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfessionalsTab(List<TestProfessional> professionals) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: professionals.length,
      itemBuilder: (context, index) {
        final pro = professionals[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: TestColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TestColors.cardBorder),
            boxShadow: TestDecorations.cardShadow,
          ),
          child: Row(
            children: [
              CircleAvatar(radius: 26, backgroundImage: NetworkImage(pro.avatarUrl)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(pro.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(width: 6),
                        const Icon(Icons.verified_rounded, color: TestColors.navy, size: 16),
                      ],
                    ),
                    Text(pro.specialization, style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                    Text('${pro.completedJobs} Jobs Completed • Rating: ★ ${pro.rating}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TestColors.navy)),
                  ],
                ),
              ),
              Switch(
                value: pro.isAvailable,
                activeColor: TestColors.navy,
                onChanged: (val) {
                  setState(() {
                    pro.isAvailable = val;
                  });
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuotationsTab(List<TestQuotation> quotations) {
    if (quotations.isEmpty) {
      return const Center(child: Text('No quotations generated yet', style: TextStyle(color: TestColors.textMuted)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: quotations.length,
      itemBuilder: (context, index) {
        final q = quotations[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: TestColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TestColors.cardBorder),
            boxShadow: TestDecorations.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Quotation #${q.quotationId}', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy, fontSize: 13)),
                  Text(q.status, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: TestColors.black)),
                ],
              ),
              const SizedBox(height: 6),
              Text('Problem: ${q.problemIdentified}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Text('Total Quoted: ₹${q.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: TestColors.navy)),
            ],
          ),
        );
      },
    );
  }
}
