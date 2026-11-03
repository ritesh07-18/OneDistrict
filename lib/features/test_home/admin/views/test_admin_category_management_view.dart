import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAdminCategoryManagementView extends StatefulWidget {
  const TestAdminCategoryManagementView({super.key});

  @override
  State<TestAdminCategoryManagementView> createState() =>
      _TestAdminCategoryManagementViewState();
}

class _TestAdminCategoryManagementViewState
    extends State<TestAdminCategoryManagementView> {
  final _store = TestHomeStore.instance;

  void _toggleCategory(TestCategoryItem cat, bool newValue) {
    final activeBookingsCount = _store.bookings
        .where((b) =>
            b.categoryName.toLowerCase() == cat.name.toLowerCase() &&
            b.status != 'Completed' &&
            b.status != 'Closed')
        .length;

    if (!newValue && activeBookingsCount > 0) {
      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Disable Category Confirmation', style: TextStyle(fontWeight: FontWeight.w800)),
          content: Text(
            'The category "${cat.name}" has $activeBookingsCount active customer booking(s). Disabling it will hide it from new customer bookings while leaving existing active bookings intact. Proceed?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: TestColors.textMuted)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                _store.toggleCategoryEnabled(cat.name, false);
              },
              style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
              child: const Text('Disable Category'),
            ),
          ],
        ),
      );
    } else {
      _store.toggleCategoryEnabled(cat.name, newValue);
    }
  }

  void _showEditCategoryModal(BuildContext context, TestCategoryItem cat) {
    final nameCtrl = TextEditingController(text: cat.name);
    final descCtrl = TextEditingController(text: cat.description);

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Category: ${cat.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Category Title:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                filled: true,
                fillColor: TestColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Description:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: descCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                filled: true,
                fillColor: TestColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              _store.logActivity(
                adminUser: 'Founder Admin',
                action: 'Edited Category Details',
                details: 'Updated title/description for category "${cat.name}".',
                recordId: cat.id,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Category "${cat.name}" updated!'), backgroundColor: TestColors.navy),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
            child: const Text('Save Changes'),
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
        final categories = _store.categories;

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
                      'Service Categories Management (16)',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Independent ON/OFF category controls, display ordering, and customer app visibility',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('New category form initialized in test store.'), backgroundColor: TestColors.navy),
                    );
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Category', style: TextStyle(fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Categories Management Table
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
                      DataColumn(label: Text('Illustration', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Category Name', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Description', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Visibility', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('ON/OFF Toggle', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.w800))),
                    ],
                    rows: categories.map((cat) {
                      return DataRow(
                        cells: [
                          DataCell(
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                cat.illustrationUrl,
                                width: 38,
                                height: 38,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, _) => Container(width: 38, height: 38, color: TestColors.navy),
                              ),
                            ),
                          ),
                          DataCell(
                            Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w800, color: TestColors.black)),
                          ),
                          DataCell(
                            SizedBox(
                              width: 220,
                              child: Text(cat.description, style: const TextStyle(fontSize: 11, color: TestColors.textMuted), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: cat.isEnabled ? TestColors.navy : TestColors.textMuted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                cat.isEnabled ? 'ACTIVE ON APP' : 'HIDDEN',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          DataCell(
                            Switch(
                              value: cat.isEnabled,
                              activeThumbColor: TestColors.navy,
                              onChanged: (val) => _toggleCategory(cat, val),
                            ),
                          ),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.edit_rounded, color: TestColors.navy, size: 20),
                              onPressed: () => _showEditCategoryModal(context, cat),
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
