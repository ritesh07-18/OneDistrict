import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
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
  String? _expandedCategory;

  void _toggleCategory(TestCategoryItem cat, bool newValue) {
    final activeBookingsCount = _store.bookings
        .where((b) =>
            b.categoryName.toLowerCase() == cat.name.toLowerCase() &&
            b.status != 'completed' &&
            b.status != 'Closed' &&
            b.status != 'cancelled')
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category & Service ON/OFF Management (${categories.length})',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Backend-driven visibility toggles for categories and individual sub-services across OneDistrict app',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('New category form initialized.'), backgroundColor: TestColors.navy),
                    );
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Category', style: TextStyle(fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Category Management Cards List
            ...categories.map((cat) {
              final subServices = TestServiceCatalog.getSubServices(cat.name);
              final isExpanded = _expandedCategory == cat.name;

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: TestColors.cardBorder),
                  boxShadow: TestDecorations.cardShadow,
                ),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          cat.illustrationUrl,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, _) => Container(width: 48, height: 48, color: TestColors.navy),
                        ),
                      ),
                      title: Row(
                        children: [
                          Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TestColors.black)),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: cat.isEnabled ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              cat.isEnabled ? 'ACTIVE ON APP' : 'DISABLED',
                              style: TextStyle(
                                color: cat.isEnabled ? const Color(0xFF15803D) : TestColors.textMuted,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('${subServices.length} Sub-Services • ${cat.description}', style: const TextStyle(fontSize: 11.5, color: TestColors.textMuted)),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: cat.isEnabled,
                            activeThumbColor: TestColors.navy,
                            onChanged: (val) => _toggleCategory(cat, val),
                          ),
                          IconButton(
                            icon: Icon(isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: TestColors.navy),
                            onPressed: () {
                              setState(() {
                                _expandedCategory = isExpanded ? null : cat.name;
                              });
                            },
                          ),
                        ],
                      ),
                    ),

                    // Expandable Sub-Services List
                    if (isExpanded) ...[
                      const Divider(height: 1),
                      Container(
                        color: TestColors.background,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Individual Sub-Services for "${cat.name}"', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TestColors.navy)),
                            const SizedBox(height: 10),
                            ...subServices.map((sub) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: TestColors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: TestColors.cardBorder),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.network(
                                      sub.imageUrl,
                                      width: 36,
                                      height: 36,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, _) => Container(width: 36, height: 36, color: TestColors.navy),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                                        Text('₹${sub.startingPrice.toStringAsFixed(0)} ${sub.unitLabel}', style: const TextStyle(fontSize: 10.5, color: TestColors.navy, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: sub.isEnabled,
                                    activeThumbColor: TestColors.navy,
                                    onChanged: (val) {
                                      setState(() {
                                        sub.isEnabled = val;
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Service "${sub.name}" ${val ? "Enabled" : "Disabled"}!'),
                                          backgroundColor: TestColors.navy,
                                          duration: const Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            )),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
