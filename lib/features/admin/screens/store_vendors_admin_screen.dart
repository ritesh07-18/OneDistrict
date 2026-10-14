import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/features/grocery/screens/grocery_owner_orders_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_store_edit_screen.dart';
import 'package:onedistrict/core/utils/error_message.dart';

class StoreVendorsAdminScreen extends StatefulWidget {
  const StoreVendorsAdminScreen({super.key});

  @override
  State<StoreVendorsAdminScreen> createState() => _StoreVendorsAdminScreenState();
}

class _StoreVendorsAdminScreenState extends State<StoreVendorsAdminScreen> {
  List<Map<String, dynamic>> _stores = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final stores = await GroceryService.fetchStoreVendors();
      if (!mounted) return;
      setState(() {
        _stores = stores;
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

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(message)));
  }

  Future<void> _addStore() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const GroceryStoreEditScreen()),
    );
    if (created == true && mounted) {
      _toast(tr('od_store_created'));
      _load();
    }
  }

  Future<void> _assignVendor(Map<String, dynamic> store) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final storeId = (store['store_id'] as num).toInt();
    final controller = TextEditingController();
    var results = <Map<String, dynamic>>[];
    var searching = false;

    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('${tr('od_assign_vendor')} - ${store['store_name']}'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: tr('od_search_vendor_hint'),
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (value) async {
                    if (value.trim().isEmpty) {
                      setDialogState(() => results = []);
                      return;
                    }
                    setDialogState(() => searching = true);
                    try {
                      final found = await GroceryService.searchUsers(value.trim());
                      if (mounted) setDialogState(() { results = found; searching = false; });
                    } catch (_) {
                      if (mounted) setDialogState(() => searching = false);
                    }
                  },
                ),
                const SizedBox(height: 8),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: OneDistrictThreeDotLoader(dotSize: 6),
                  )
                else if (results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(tr('od_no_vendor_results'),
                        style: const TextStyle(fontSize: 13, color: Colors.grey)),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final u in results)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.person_outline),
                            title: Text(u['name']?.toString() ?? ''),
                            subtitle: Text(
                              u['phone']?.toString() ?? u['email']?.toString() ?? '',
                            ),
                            onTap: () => Navigator.pop(
                                dialogContext, u['id']?.toString()),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('cancel')),
            ),
          ],
        ),
      ),
    );

    if (selected == null || !mounted) return;
    try {
      await GroceryService.assignStoreVendor(storeId, ownerId: selected);
      if (!mounted) return;
      _toast(tr('od_vendor_assigned'));
      _load();
    } catch (e) {
      if (!mounted) return;
      _toast(userErrorMessage(e));
    }
  }

  Future<void> _clearVendor(Map<String, dynamic> store) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final storeId = (store['store_id'] as num).toInt();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('od_clear_vendor_title')),
        content: Text(tr('od_clear_vendor_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('od_clear_vendor_yes'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await GroceryService.assignStoreVendor(storeId, ownerId: null);
      if (!mounted) return;
      _toast(tr('od_vendor_cleared'));
      _load();
    } catch (e) {
      if (!mounted) return;
      _toast(userErrorMessage(e));
    }
  }

  Future<void> _visitStore(Map<String, dynamic> store) async {
    try {
      final data = await GroceryService.fetchStore((store['store_id'] as num).toInt());
      if (!mounted || data == null) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GroceryOwnerHomeScreen(
            initialStore: data,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _toast(userErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_store_vendors')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addStore,
        backgroundColor: const Color(0xFF16A34A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business_outlined),
        label: Text(tr('od_add_store')),
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : _error.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_error, style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(tr('retry')),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _stores.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final store = _stores[i];
                      final ownerName = store['owner_name']?.toString();
                      final ownerPhone = store['owner_phone']?.toString() ?? '';
                      final hasOwner = ownerName != null && ownerName.isNotEmpty;
                      return Card(
                        elevation: 0,
                        color: Theme.of(context).colorScheme.surface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF16A34A).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(Icons.storefront, color: Color(0xFF16A34A)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(store['store_name']?.toString() ?? '',
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                        if ((store['store_location']?.toString() ?? '').isNotEmpty)
                                          Text(store['store_location'].toString(),
                                              style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: hasOwner
                                      ? const Color(0xFF16A34A).withValues(alpha: 0.08)
                                      : Colors.grey.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      hasOwner ? Icons.person : Icons.person_off_outlined,
                                      size: 18,
                                      color: hasOwner ? const Color(0xFF16A34A) : Colors.grey,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        hasOwner
                                            ? '$ownerName${ownerPhone.isNotEmpty ? ' \u00b7 $ownerPhone' : ''}'
                                            : tr('od_no_vendor'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: hasOwner ? const Color(0xFF15803D) : Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _assignVendor(store),
                                      icon: Icon(
                                        hasOwner ? Icons.swap_horiz : Icons.person_add_alt,
                                        size: 18,
                                      ),
                                      label: Text(tr(hasOwner ? 'od_change_vendor' : 'od_assign_vendor')),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF2563EB),
                                        side: const BorderSide(color: Color(0xFF2563EB)),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                  if (hasOwner) ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _clearVendor(store),
                                        icon: const Icon(Icons.person_remove_outlined, size: 18),
                                        label: Text(tr('od_remove_vendor')),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFFEF4444),
                                          side: const BorderSide(color: Color(0xFFEF4444)),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (hasOwner) ...[
                                const SizedBox(height: 8),
                                TextButton.icon(
                                  onPressed: () => _visitStore(store),
                                  icon: const Icon(Icons.storefront, size: 16),
                                  label: Text(tr('od_manage_this_store')),
                                  style: TextButton.styleFrom(foregroundColor: const Color(0xFF2563EB)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}