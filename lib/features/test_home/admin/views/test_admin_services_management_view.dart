import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAdminServicesManagementView extends StatefulWidget {
  const TestAdminServicesManagementView({super.key});

  @override
  State<TestAdminServicesManagementView> createState() =>
      _TestAdminServicesManagementViewState();
}

class _TestAdminServicesManagementViewState
    extends State<TestAdminServicesManagementView> {
  final _store = TestHomeStore.instance;
  String _selectedCategoryName = 'Electrician';

  void _showAddServiceModal(BuildContext context) {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '199');
    final descCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Add New Service to $_selectedCategoryName', style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Service Name')),
            const SizedBox(height: 8),
            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Starting Price (₹)')),
            const SizedBox(height: 8),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              _store.logActivity(
                adminUser: 'Founder Admin',
                action: 'Added Service',
                details: 'Added "${titleCtrl.text}" to $_selectedCategoryName.',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Added "${titleCtrl.text}" to $_selectedCategoryName'), backgroundColor: TestColors.navy),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
            child: const Text('Save Service'),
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
        final categoryItem = _store.categories.firstWhere(
          (c) => c.name.toLowerCase() == _selectedCategoryName.toLowerCase(),
          orElse: () => _store.categories.first,
        );

        final subServices = TestServiceCatalog.getSubServices(categoryItem.name);
        final isParentCategoryEnabled = categoryItem.isEnabled;

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Top Section Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Subcategories & Individual Services Management',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Granular ON/OFF toggles per sub-service with parent category availability hierarchy',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddServiceModal(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Service', style: TextStyle(fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Category Selector Filter Chips
            SizedBox(
              height: 44,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _store.categories.length,
                itemBuilder: (context, index) {
                  final cat = _store.categories[index];
                  final isSelected = _selectedCategoryName == cat.name;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${cat.name}${cat.isEnabled ? "" : " (OFF)"}'),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedCategoryName = cat.name;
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

            // Parent Availability Banner
            if (!isParentCategoryEnabled) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: TestColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TestColors.navy.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: TestColors.navy, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Parent Category "${categoryItem.name}" is currently turned OFF. Individual sub-services are temporarily hidden from the customer app.',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TestColors.navy),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Sub-services Data Table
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
                      DataColumn(label: Text('Image', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Sub-Service Name', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Subcategory', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Starting Price', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Effective Status', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Service ON/OFF', style: TextStyle(fontWeight: FontWeight.w800))),
                    ],
                    rows: subServices.map((sub) {
                      final isEffectiveActive = isParentCategoryEnabled && sub.isEnabled;

                      return DataRow(
                        cells: [
                          DataCell(
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                sub.imageUrl,
                                width: 38,
                                height: 38,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, _) => Container(width: 38, height: 38, color: TestColors.navy),
                              ),
                            ),
                          ),
                          DataCell(
                            Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w800, color: TestColors.black)),
                          ),
                          DataCell(
                            Text(sub.subcategoryName, style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                          ),
                          DataCell(
                            Text('₹${sub.startingPrice.toStringAsFixed(0)} / ${sub.unitLabel}', style: const TextStyle(fontWeight: FontWeight.w800, color: TestColors.navy)),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isEffectiveActive ? TestColors.navy : TestColors.textMuted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isEffectiveActive ? 'AVAILABLE' : 'UNAVAILABLE',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          DataCell(
                            Switch(
                              value: sub.isEnabled,
                              activeThumbColor: TestColors.navy,
                              onChanged: (val) {
                                _store.toggleServiceEnabled(_selectedCategoryName, sub.id, val);
                              },
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
