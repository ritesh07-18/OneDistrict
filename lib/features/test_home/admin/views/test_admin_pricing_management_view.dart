import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAdminPricingManagementView extends StatefulWidget {
  const TestAdminPricingManagementView({super.key});

  @override
  State<TestAdminPricingManagementView> createState() =>
      _TestAdminPricingManagementViewState();
}

class _TestAdminPricingManagementViewState
    extends State<TestAdminPricingManagementView> {
  final _store = TestHomeStore.instance;
  String _selectedCategory = 'Electrician';
  String _searchQuery = '';

  void _showEditPriceModal(BuildContext context, TestSubService sub) {
    final priceCtrl = TextEditingController(text: sub.startingPrice.toStringAsFixed(0));
    final durationCtrl = TextEditingController(text: sub.duration);
    final reasonCtrl = TextEditingController(text: 'Local market rate adjustment for district coverage');

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Price: ${sub.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Current Rate: ₹${sub.startingPrice.toStringAsFixed(0)} (${sub.unitLabel})', style: const TextStyle(fontWeight: FontWeight.w700, color: TestColors.navy)),
            const SizedBox(height: 12),
            const Text('New Rate (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                filled: true,
                fillColor: TestColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Estimated Service Duration:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: durationCtrl,
              decoration: InputDecoration(
                filled: true,
                fillColor: TestColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Reason for Price Change:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(
                filled: true,
                fillColor: TestColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newPrice = double.tryParse(priceCtrl.text) ?? sub.startingPrice;
              final reason = reasonCtrl.text.trim();

              setState(() {
                sub.duration = durationCtrl.text.trim();
              });

              _store.updateServicePrice(_selectedCategory, sub.id, newPrice, reason, adminUser: 'Founder Admin');

              Navigator.pop(dialogCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Updated "${sub.name}" rate to ₹${newPrice.toStringAsFixed(0)}!'),
                  backgroundColor: TestColors.navy,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
            child: const Text('Save Price Change'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final categories = _store.categories.where((c) => c.isEnabled).toList();
        final subServices = TestServiceCatalog.getSubServices(_selectedCategory);
        final filteredSubServices = subServices.where((sub) {
          return _searchQuery.isEmpty ||
              sub.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              sub.pricingType.toLowerCase().contains(_searchQuery.toLowerCase());
        }).toList();

        final history = _store.priceHistory;

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Top Header
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Centralized Sub-Service Pricing Management',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage rates, unit models, durations, inspection fees, and audit history across all individual sub-services',
                  style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Search & Category Bar
            Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Search individual sub-service or pricing type...',
                      prefixIcon: const Icon(Icons.search, color: TestColors.navy),
                      filled: true,
                      fillColor: TestColors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TestColors.cardBorder)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Category Filter Chips
            SizedBox(
              height: 44,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  final isSelected = _selectedCategory == cat.name;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat.name),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedCategory = cat.name;
                          });
                        }
                      },
                      selectedColor: TestColors.navy,
                      backgroundColor: TestColors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : TestColors.black,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                      side: BorderSide(color: isSelected ? TestColors.navy : TestColors.cardBorder),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),

            // Services Pricing Configuration Table
            Container(
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(TestColors.background),
                    columns: const [
                      DataColumn(label: Text('Sub-Service Name', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Pricing Model', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Current Rate', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Previous Rate', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Duration', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Unit Label', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Edit Rate', style: TextStyle(fontWeight: FontWeight.w800))),
                    ],
                    rows: filteredSubServices.map((sub) {
                      return DataRow(
                        cells: [
                          DataCell(Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w800, color: TestColors.black))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: TestColors.navy.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                              child: Text(sub.pricingType.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: TestColors.navy)),
                            ),
                          ),
                          DataCell(Text('₹${sub.startingPrice.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy, fontSize: 15))),
                          DataCell(Text(sub.previousPrice != null ? '₹${sub.previousPrice!.toStringAsFixed(0)}' : '—', style: const TextStyle(color: TestColors.textMuted))),
                          DataCell(Text(sub.duration, style: const TextStyle(fontSize: 12, color: TestColors.black))),
                          DataCell(Text(sub.unitLabel, style: const TextStyle(fontSize: 12, color: TestColors.black))),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.edit_note_rounded, color: TestColors.navy, size: 22),
                              onPressed: () => _showEditPriceModal(context, sub),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),

            // Price History Audit Log Table
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Price Change Audit History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 14),
                  if (history.isEmpty)
                    const Text('No price changes recorded yet.', style: TextStyle(fontSize: 12, color: TestColors.textMuted))
                  else
                    Table(
                      border: TableBorder.all(color: TestColors.divider, width: 1),
                      columnWidths: const {
                        0: FixedColumnWidth(160),
                        1: FixedColumnWidth(100),
                        2: FixedColumnWidth(100),
                        3: FixedColumnWidth(120),
                        4: FlexColumnWidth(),
                      },
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(color: TestColors.background),
                          children: [
                            _tableHeader('Service'),
                            _tableHeader('Old Price'),
                            _tableHeader('New Price'),
                            _tableHeader('Admin User'),
                            _tableHeader('Reason'),
                          ],
                        ),
                        ...history.map(
                          (h) => TableRow(
                            children: [
                              _tableCell(h.serviceName),
                              _tableCell('₹${h.previousPrice.toStringAsFixed(0)}'),
                              _tableCell('₹${h.newPrice.toStringAsFixed(0)}'),
                              _tableCell(h.changedBy),
                              _tableCell(h.reason),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _tableHeader(String txt) => Padding(padding: const EdgeInsets.all(10), child: Text(txt, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.black)));
  Widget _tableCell(String txt) => Padding(padding: const EdgeInsets.all(10), child: Text(txt, style: const TextStyle(fontSize: 11, color: TestColors.black)));
}
