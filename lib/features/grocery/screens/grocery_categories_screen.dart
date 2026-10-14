import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';

/// Dedicated category management for a store: list, add, rename, delete.
/// Categories group products on the storefront via the filter chips.
class GroceryCategoriesScreen extends StatefulWidget {
  final GroceryStore store;
  const GroceryCategoriesScreen({super.key, required this.store});

  @override
  State<GroceryCategoriesScreen> createState() => _GroceryCategoriesScreenState();
}

class _GroceryCategoriesScreenState extends State<GroceryCategoriesScreen> {
  List<GroceryCategory> _categories = [];
  bool _loading = true;
  String _error = '';
  bool _adding = false;
  bool _seeding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final cats = await GroceryService.fetchCategories(widget.store.id);
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _loading = false;
        _error = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Future<void> _addCategory() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_add_category')),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: tr('od_category_name'),
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.category_outlined, size: 20),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(
            onPressed: ctrl.text.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(tr('od_add'), style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.trim().isEmpty) return;
    setState(() => _adding = true);
    try {
      await GroceryService.createCategory(widget.store.id, name.trim());
      if (!mounted) return;
      setState(() => _adding = false);
      _showSnack(tr('od_category_added'), const Color(0xFF2563EB));
      _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _adding = false);
      _showSnack(userErrorMessage(e), const Color(0xFFEF4444));
    }
  }

  Future<void> _renameCategory(GroceryCategory cat) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ctrl = TextEditingController(text: cat.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_rename_category')),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: tr('od_category_name'),
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.drive_file_rename_outline, size: 20),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () {
              final trimmed = ctrl.text.trim();
              if (trimmed.isEmpty || trimmed == cat.name) {
                Navigator.pop(ctx);
              } else {
                Navigator.pop(ctx, trimmed);
              }
            },
            child: Text(tr('save_changes'), style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.trim().isEmpty || name.trim() == cat.name) return;
    try {
      await GroceryService.renameCategory(cat.id, name.trim());
      if (!mounted) return;
      _showSnack(tr('od_category_updated'), const Color(0xFF2563EB));
      _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(userErrorMessage(e), const Color(0xFFEF4444));
    }
  }

  Future<void> _deleteCategory(GroceryCategory cat) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_delete_category_title')),
        content: Text(tr('od_delete_category_confirm')),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('od_delete'), style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await GroceryService.deleteCategory(cat.id);
      if (!mounted) return;
      _showSnack(tr('od_category_deleted'), const Color(0xFFEF4444));
      _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(userErrorMessage(e), const Color(0xFFEF4444));
    }
  }

  Future<void> _seedStandard() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    setState(() => _seeding = true);
    try {
      await GroceryService.seedDefaultCategories(widget.store.id);
      if (!mounted) return;
      setState(() => _seeding = false);
      _showSnack(tr('od_categories_added'), const Color(0xFF2563EB));
      _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _seeding = false);
      _showSnack(userErrorMessage(e), const Color(0xFFEF4444));
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
      ));
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_categories')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _seeding || _adding ? null : _seedStandard,
            tooltip: tr('od_standard_categories'),
            icon: _seeding
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: OneDistrictThreeDotLoader(color: Colors.white),
                  )
                : const Icon(Icons.auto_awesome),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _adding ? null : _addCategory,
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: _adding
            ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(color: Colors.white))
            : const Icon(Icons.add),
        label: Text(tr('od_add_category')),
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : _error.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$_error\n', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(tr('retry'))),
                    ],
                  ),
                )
              : _categories.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.category_outlined, size: 56, color: Colors.grey),
                            const SizedBox(height: 12),
                            Text(tr('od_no_categories'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: _addCategory,
                              icon: const Icon(Icons.add),
                              label: Text(tr('od_add_category')),
                            ),
                            const SizedBox(height: 8),
                            FilledButton.tonalIcon(
                              onPressed: _seeding ? null : _seedStandard,
                              icon: _seeding
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: OneDistrictThreeDotLoader(),
                                    )
                                  : const Icon(Icons.auto_awesome),
                              label: Text(tr('od_standard_categories')),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        itemCount: _categories.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final cat = _categories[i];
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.category_outlined, color: Color(0xFF2563EB), size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(cat.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                ),
                                IconButton(
                                  onPressed: () => _renameCategory(cat),
                                  icon: const Icon(Icons.edit_outlined, size: 20, color: Color(0xFF2563EB)),
                                  tooltip: tr('od_rename'),
                                ),
                                IconButton(
                                  onPressed: () => _deleteCategory(cat),
                                  icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFEF4444)),
                                  tooltip: tr('od_delete'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}