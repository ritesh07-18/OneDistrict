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
  int _selectedTab = 0; // 0: All Categories, 1: Add New Category, 2: Pricing Management
  String? _expandedCategory;
  String _searchQuery = '';
  String _pricingSearchQuery = '';

  // Controllers for Add New Category Form
  final _newCatNameCtrl = TextEditingController();
  final _newCatDescCtrl = TextEditingController();
  final _newCatImageCtrl = TextEditingController(text: 'https://images.unsplash.com/photo-1581092335397-9583fe92d232?w=500&auto=format&fit=crop&q=80');
  bool _newCatActive = true;

  // Dynamic Sub-Service Rows for New Category Form
  final List<_NewSubServiceFormEntry> _newSubRows = [
    _NewSubServiceFormEntry(),
  ];

  @override
  void dispose() {
    _newCatNameCtrl.dispose();
    _newCatDescCtrl.dispose();
    _newCatImageCtrl.dispose();
    for (final row in _newSubRows) {
      row.dispose();
    }
    super.dispose();
  }

  void _toggleCategory(TestCategoryItem cat, bool newValue) {
    _store.toggleCategoryEnabled(cat.name, newValue);
    setState(() {});
  }

  void _showEditCategoryModal(BuildContext context, TestCategoryItem cat) {
    final nameCtrl = TextEditingController(text: cat.name);
    final descCtrl = TextEditingController(text: cat.description);
    final imageCtrl = TextEditingController(text: cat.illustrationUrl);

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Category: ${cat.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Category Name:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                TextField(controller: nameCtrl, decoration: _inputDec('Category Name')),
                const SizedBox(height: 12),
                const Text('Description:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                TextField(controller: descCtrl, maxLines: 2, decoration: _inputDec('Description')),
                const SizedBox(height: 12),
                const Text('Illustration Image URL:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                TextField(controller: imageCtrl, decoration: _inputDec('Image URL')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              cat.description = descCtrl.text.trim();
              cat.illustrationUrl = imageCtrl.text.trim();
              _store.logActivity(
                adminUser: 'Founder Admin',
                action: 'Edited Category Details',
                details: 'Updated details for category "${cat.name}".',
                recordId: cat.id,
              );
              Navigator.pop(dialogCtx);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Category "${cat.name}" updated successfully!'), backgroundColor: TestColors.navy),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void _showAddSubServiceModal(BuildContext context, TestCategoryItem cat) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'per visit');
    final imageCtrl = TextEditingController(text: cat.illustrationUrl);
    bool isActive = true;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Add Sub-Service to "${cat.name}"', style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Sub-Service Name:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: nameCtrl, decoration: _inputDec('e.g. Geyser Installation')),
                  const SizedBox(height: 12),
                  const Text('Description:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: descCtrl, maxLines: 2, decoration: _inputDec('Brief description of service')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Price (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: _inputDec('e.g. 299')),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Pricing Unit:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            TextField(controller: unitCtrl, decoration: _inputDec('e.g. per visit')),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Image URL:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: imageCtrl, decoration: _inputDec('https://...')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Active Status:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Switch(
                        value: isActive,
                        activeThumbColor: TestColors.navy,
                        onChanged: (val) => setModalState(() => isActive = val),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                final price = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
                if (name.isEmpty || price <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter a valid name and positive price.'), backgroundColor: Colors.red),
                  );
                  return;
                }
                final newSub = TestSubService(
                  id: 'sub_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  categoryName: cat.name,
                  subcategoryName: 'General',
                  imageUrl: imageCtrl.text.trim().isEmpty ? cat.illustrationUrl : imageCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  startingPrice: price,
                  unitLabel: unitCtrl.text.trim(),
                  isEnabled: isActive,
                );
                TestServiceCatalog.addSubService(cat.name, newSub);
                _store.logActivity(
                  adminUser: 'Founder Admin',
                  action: 'Added Sub-Service',
                  details: 'Added sub-service "$name" to "${cat.name}" at ₹$price ${unitCtrl.text.trim()}',
                  recordId: newSub.id,
                );
                Navigator.pop(dialogCtx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Sub-service "$name" added successfully!'), backgroundColor: TestColors.navy),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
              child: const Text('Add Sub-Service'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditPriceModal(BuildContext context, TestCategoryItem cat, TestSubService sub) {
    final priceCtrl = TextEditingController(text: sub.startingPrice.toStringAsFixed(0));
    final unitCtrl = TextEditingController(text: sub.unitLabel);

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Price: ${sub.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('New Price (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: _inputDec('e.g. 199')),
            const SizedBox(height: 12),
            const Text('Pricing Unit:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(controller: unitCtrl, decoration: _inputDec('e.g. per switch')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newPrice = double.tryParse(priceCtrl.text.trim()) ?? -1;
              if (newPrice < 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a valid positive price.'), backgroundColor: Colors.red),
                );
                return;
              }
              sub.startingPrice = newPrice;
              sub.unitLabel = unitCtrl.text.trim();
              _store.logActivity(
                adminUser: 'Founder Admin',
                action: 'Updated Sub-Service Price',
                details: 'Updated price for "${sub.name}" to ₹$newPrice ${sub.unitLabel}',
                recordId: sub.id,
              );
              Navigator.pop(dialogCtx);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Price updated for "${sub.name}" to ₹$newPrice ${sub.unitLabel}!'), backgroundColor: TestColors.navy),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
            child: const Text('Save Price'),
          ),
        ],
      ),
    );
  }

  void _showEditSubServiceModal(BuildContext context, TestCategoryItem cat, TestSubService sub) {
    final nameCtrl = TextEditingController(text: sub.name);
    final descCtrl = TextEditingController(text: sub.description);
    final priceCtrl = TextEditingController(text: sub.startingPrice.toStringAsFixed(0));
    final unitCtrl = TextEditingController(text: sub.unitLabel);
    final imageCtrl = TextEditingController(text: sub.imageUrl);
    bool isActive = sub.isEnabled;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Edit Details: ${sub.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Sub-Service Name:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: nameCtrl, decoration: _inputDec('Name')),
                  const SizedBox(height: 12),
                  const Text('Description:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: descCtrl, maxLines: 2, decoration: _inputDec('Description')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Price (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: _inputDec('Price')),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Pricing Unit:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            TextField(controller: unitCtrl, decoration: _inputDec('Unit')),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Image URL:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  TextField(controller: imageCtrl, decoration: _inputDec('Image URL')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Active Status:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Switch(
                        value: isActive,
                        activeThumbColor: TestColors.navy,
                        onChanged: (val) => setModalState(() => isActive = val),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                sub.name = nameCtrl.text.trim();
                sub.description = descCtrl.text.trim();
                sub.startingPrice = double.tryParse(priceCtrl.text.trim()) ?? sub.startingPrice;
                sub.unitLabel = unitCtrl.text.trim();
                sub.imageUrl = imageCtrl.text.trim();
                sub.isEnabled = isActive;
                _store.logActivity(
                  adminUser: 'Founder Admin',
                  action: 'Updated Sub-Service Details',
                  details: 'Updated details for sub-service "${sub.name}".',
                  recordId: sub.id,
                );
                Navigator.pop(dialogCtx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Sub-service "${sub.name}" updated successfully!'), backgroundColor: TestColors.navy),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showArchiveConfirmation(BuildContext context, TestCategoryItem cat, TestSubService sub) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Archive Sub-Service', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
          'Are you sure you want to archive "${sub.name}"? It will be hidden from new customer bookings while preserving all historical booking records, invoices, and past pricing.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel', style: TextStyle(color: TestColors.textMuted))),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              TestServiceCatalog.archiveSubService(cat.name, sub.id);
              _store.logActivity(
                adminUser: 'Founder Admin',
                action: 'Archived Sub-Service',
                details: 'Archived sub-service "${sub.name}" under "${cat.name}".',
                recordId: sub.id,
              );
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Sub-service "${sub.name}" archived successfully!'), backgroundColor: TestColors.navy),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
  }

  void _saveNewCategory() {
    final catName = _newCatNameCtrl.text.trim();
    if (catName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a category name.'), backgroundColor: Colors.red),
      );
      return;
    }

    final subsToSave = <TestSubService>[];
    for (int i = 0; i < _newSubRows.length; i++) {
      final row = _newSubRows[i];
      final name = row.nameCtrl.text.trim();
      final price = double.tryParse(row.priceCtrl.text.trim()) ?? 0.0;
      if (name.isEmpty || price <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sub-service #${i + 1} requires a valid name and positive price.'), backgroundColor: Colors.red),
        );
        return;
      }
      subsToSave.add(
        TestSubService(
          id: 'sub_new_${DateTime.now().millisecondsSinceEpoch}_$i',
          name: name,
          categoryName: catName,
          subcategoryName: 'General',
          imageUrl: _newCatImageCtrl.text.trim().isEmpty ? 'https://images.unsplash.com/photo-1581092335397-9583fe92d232?w=500&auto=format&fit=crop&q=80' : _newCatImageCtrl.text.trim(),
          description: row.descCtrl.text.trim(),
          startingPrice: price,
          unitLabel: row.unitCtrl.text.trim(),
          isEnabled: row.isActive,
        ),
      );
    }

    final newCat = TestCategoryItem(
      id: 'cat_${DateTime.now().millisecondsSinceEpoch}',
      name: catName,
      illustrationUrl: _newCatImageCtrl.text.trim(),
      description: _newCatDescCtrl.text.trim(),
      isEnabled: _newCatActive,
      keywords: [catName.toLowerCase()],
    );

    _store.addCategoryWithSubServices(newCat, subsToSave);

    // Reset form
    _newCatNameCtrl.clear();
    _newCatDescCtrl.clear();
    for (final row in _newSubRows) {
      row.dispose();
    }
    _newSubRows.clear();
    _newSubRows.add(_NewSubServiceFormEntry());

    setState(() {
      _selectedTab = 0; // Switch to All Categories tab
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Category "$catName" and ${subsToSave.length} sub-services created successfully!'), backgroundColor: TestColors.navy),
    );
  }

  InputDecoration _inputDec(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: TestColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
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
            // Top Section Header & Tabs
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Service & Pricing Management',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Centralized category management, sub-service configuration, and global pricing controls',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                    ),
                  ],
                ),
                Row(
                  children: [
                    _tabButton(0, 'All Categories', Icons.list_alt_rounded),
                    const SizedBox(width: 8),
                    _tabButton(1, 'Add New Category', Icons.add_circle_outline_rounded),
                    const SizedBox(width: 8),
                    _tabButton(2, 'Pricing Management', Icons.payments_rounded),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            if (_selectedTab == 0) ...[
              // TAB 0: ALL CATEGORIES
              TextField(
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'Search categories...',
                  prefixIcon: const Icon(Icons.search, color: TestColors.navy),
                  filled: true,
                  fillColor: TestColors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TestColors.cardBorder)),
                ),
              ),
              const SizedBox(height: 16),

              ...categories.where((cat) {
                if (_searchQuery.isEmpty) return true;
                return cat.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                    cat.description.toLowerCase().contains(_searchQuery.toLowerCase());
              }).map((cat) {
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
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, color: TestColors.navy, size: 20),
                              tooltip: 'Edit Category',
                              onPressed: () => _showEditCategoryModal(context, cat),
                            ),
                            const SizedBox(width: 4),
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

                      // Expandable Sub-Services List & Add Button
                      if (isExpanded) ...[
                        const Divider(height: 1),
                        Container(
                          color: TestColors.background,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Sub-Services for "${cat.name}"', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TestColors.navy)),
                                  ElevatedButton.icon(
                                    onPressed: () => _showAddSubServiceModal(context, cat),
                                    icon: const Icon(Icons.add, size: 14),
                                    label: const Text('Add Sub-Service', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TestColors.navy,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ...subServices.map((sub) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: TestColors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: sub.isEnabled ? TestColors.cardBorder : Colors.red.withValues(alpha: 0.3)),
                                ),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.network(
                                        sub.imageUrl,
                                        width: 40,
                                        height: 40,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, _) => Container(width: 40, height: 40, color: TestColors.navy),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                              if (!sub.isEnabled) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(color: Colors.red[50], borderRadius: BorderRadius.circular(4)),
                                                  child: const Text('ARCHIVED', style: TextStyle(color: Colors.red, fontSize: 8.5, fontWeight: FontWeight.bold)),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text('₹${sub.startingPrice.toStringAsFixed(0)} ${sub.unitLabel} • ${sub.description}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Edit Price Button
                                    OutlinedButton(
                                      onPressed: () => _showEditPriceModal(context, cat, sub),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        side: const BorderSide(color: TestColors.navy),
                                      ),
                                      child: const Text('Edit Price', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.navy)),
                                    ),
                                    const SizedBox(width: 6),
                                    // Edit Details Button
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 18, color: TestColors.navy),
                                      tooltip: 'Edit Details',
                                      onPressed: () => _showEditSubServiceModal(context, cat, sub),
                                    ),
                                    // ON/OFF Switch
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
                                    // More / Archive Menu
                                    PopupMenuButton<String>(
                                      icon: const Icon(Icons.more_vert, size: 18),
                                      onSelected: (val) {
                                        if (val == 'archive') {
                                          _showArchiveConfirmation(context, cat, sub);
                                        } else if (val == 'restore') {
                                          TestServiceCatalog.restoreSubService(cat.name, sub.id);
                                          setState(() {});
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Sub-service "${sub.name}" restored!'), backgroundColor: TestColors.navy),
                                          );
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        if (sub.isEnabled)
                                          const PopupMenuItem(value: 'archive', child: Text('Archive / Delete', style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)))
                                        else
                                          const PopupMenuItem(value: 'restore', child: Text('Restore Service', style: TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold))),
                                      ],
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
            ] else if (_selectedTab == 1) ...[
              // TAB 1: ADD NEW CATEGORY & SUB-SERVICES FORM
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: TestColors.cardBorder),
                  boxShadow: TestDecorations.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Create New Category', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black)),
                    const SizedBox(height: 4),
                    const Text('Fill in category details and add multiple sub-services with individual pricing.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                    const Divider(height: 28),

                    // Category Info Fields
                    const Text('Category Name *', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    TextField(controller: _newCatNameCtrl, decoration: _inputDec('e.g. Appliance Repair')),
                    const SizedBox(height: 16),
                    const Text('Category Description', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    TextField(controller: _newCatDescCtrl, maxLines: 2, decoration: _inputDec('Brief description of category')),
                    const SizedBox(height: 16),
                    const Text('Category Image URL', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    TextField(controller: _newCatImageCtrl, decoration: _inputDec('https://...')),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Text('Active Status on App', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        const Spacer(),
                        Switch(
                          value: _newCatActive,
                          activeThumbColor: TestColors.navy,
                          onChanged: (val) => setState(() => _newCatActive = val),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // Sub-Services Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Sub-Services for this Category', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: TestColors.navy)),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _newSubRows.add(_NewSubServiceFormEntry());
                            });
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('+ Add Another Sub-Service', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    ..._newSubRows.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final row = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: TestColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: TestColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('Sub-Service #${idx + 1}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: TestColors.navy)),
                                const Spacer(),
                                if (_newSubRows.length > 1)
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                    onPressed: () {
                                      setState(() {
                                        row.dispose();
                                        _newSubRows.removeAt(idx);
                                      });
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Name *', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 4),
                                      TextField(controller: row.nameCtrl, decoration: _inputDec('e.g. Geyser Repair')),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 1,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Price (₹) *', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 4),
                                      TextField(controller: row.priceCtrl, keyboardType: TextInputType.number, decoration: _inputDec('299')),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 1,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Pricing Unit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 4),
                                      TextField(controller: row.unitCtrl, decoration: _inputDec('per visit')),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Text('Description', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            TextField(controller: row.descCtrl, decoration: _inputDec('Brief description...')),
                          ],
                        ),
                      );
                    }),

                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _saveNewCategory,
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Save Category & All Sub-Services', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // TAB 2: PRICING MANAGEMENT GLOBAL TABLE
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
                    const Text('Global Pricing Management', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black)),
                    const SizedBox(height: 4),
                    const Text('Manage and update individual sub-service prices across all categories instantly.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (val) => setState(() => _pricingSearchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Search sub-services or categories for pricing...',
                        prefixIcon: const Icon(Icons.search, color: TestColors.navy),
                        filled: true,
                        fillColor: TestColors.background,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(TestColors.background),
                        columns: const [
                          DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.w800))),
                          DataColumn(label: Text('Sub-Service Name', style: TextStyle(fontWeight: FontWeight.w800))),
                          DataColumn(label: Text('Current Price', style: TextStyle(fontWeight: FontWeight.w800))),
                          DataColumn(label: Text('Pricing Unit', style: TextStyle(fontWeight: FontWeight.w800))),
                          DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800))),
                          DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.w800))),
                        ],
                        rows: [
                          for (final cat in categories)
                            for (final sub in TestServiceCatalog.getSubServices(cat.name))
                              if (_pricingSearchQuery.isEmpty ||
                                  cat.name.toLowerCase().contains(_pricingSearchQuery.toLowerCase()) ||
                                  sub.name.toLowerCase().contains(_pricingSearchQuery.toLowerCase()))
                                DataRow(
                                  cells: [
                                    DataCell(Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                                    DataCell(Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w800))),
                                    DataCell(Text('₹${sub.startingPrice.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy))),
                                    DataCell(Text(sub.unitLabel)),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: sub.isEnabled ? const Color(0xFFDCFCE7) : Colors.red[50],
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          sub.isEnabled ? 'ACTIVE' : 'ARCHIVED',
                                          style: TextStyle(
                                            color: sub.isEnabled ? const Color(0xFF15803D) : Colors.red,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      OutlinedButton(
                                        onPressed: () => _showEditPriceModal(context, cat, sub),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          side: const BorderSide(color: TestColors.navy),
                                        ),
                                        child: const Text('Edit Price', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: TestColors.navy)),
                                      ),
                                    ),
                                  ],
                                ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _tabButton(int tabIndex, String label, IconData icon) {
    final active = _selectedTab == tabIndex;
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: active ? TestColors.navy : TestColors.white,
        foregroundColor: active ? Colors.white : TestColors.black,
        elevation: active ? 2 : 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      onPressed: () => setState(() => _selectedTab = tabIndex),
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
    );
  }
}

class _NewSubServiceFormEntry {
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  final unitCtrl = TextEditingController(text: 'per visit');
  bool isActive = true;

  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();
    unitCtrl.dispose();
  }
}
