import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/screens/grocery_shop_detail_screen.dart';

/// Grocery landing page shown as the "Grocery" tab in the bottom navigation.
/// Lists all active stores and keeps the cart bar pinned at the bottom.
class GroceryHomeScreen extends StatefulWidget {
  const GroceryHomeScreen({super.key});

  @override
  State<GroceryHomeScreen> createState() => _GroceryHomeScreenState();
}

class _GroceryHomeScreenState extends State<GroceryHomeScreen> {
  List<GroceryStore> _stores = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final stores = await GroceryService.fetchStores();
      if (!mounted) return;
      setState(() {
        _stores = stores;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              tr('grocery'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _loading
                  ? const OneDistrictBagLoaderScreen()
                  : _error.isNotEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.cloud_off, size: 44, color: Colors.grey),
                              const SizedBox(height: 10),
                              Text(tr('failed_to_load'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _load,
                                icon: const Icon(Icons.refresh),
                                label: Text(tr('retry')),
                              ),
                            ],
                          ),
                        )
                      : _stores.isEmpty
                          ? _emptyState(tr)
                          : kIsWeb &&
                                  MediaQuery.sizeOf(context).width >=
                                      ResponsiveLayout.desktopWidth
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: GridView.builder(
                                      padding: EdgeInsets.zero,
                                      gridDelegate:
                                          const SliverGridDelegateWithMaxCrossAxisExtent(
                                        maxCrossAxisExtent: 460,
                                        mainAxisExtent: 92,
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12,
                                      ),
                                      itemCount: _stores.length,
                                      itemBuilder: (context, i) => _StoreTile(
                                        store: _stores[i],
                                        onTap: () async {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  GroceryShopDetailScreen(
                                                shopId: _stores[i].id,
                                                shopName: _stores[i].name,
                                              ),
                                            ),
                                          );
                                          if (mounted) setState(() {});
                                        },
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _stores.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (context, i) => _StoreTile(
                                store: _stores[i],
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => GroceryShopDetailScreen(
                                        shopId: _stores[i].id,
                                        shopName: _stores[i].name,
                                      ),
                                    ),
                                  );
                                  if (mounted) setState(() {});
                                },
),
                            ),
                  ),
            ),
        ],
      ),
    );
  }

  Widget _emptyState(String Function(String) tr) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.storefront, size: 44, color: Colors.grey),
          const SizedBox(height: 10),
          Text(tr('no_grocery_shops'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(tr('check_later'), style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

class _StoreTile extends StatelessWidget {
  final GroceryStore store;
  final VoidCallback onTap;
  const _StoreTile({required this.store, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
          ),
          child: Row(
            children: [
              Container(
                height: 52,
                width: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF60A5FA)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(child: Icon(Icons.storefront, color: Colors.white, size: 26)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: store.isOpen
                                ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                                : const Color(0xFFEF4444).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            store.isOpen ? tr('od_open') : tr('od_closed'),
                            style: TextStyle(
                              color: store.isOpen ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (store.hoursLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            store.hoursLabel,
                            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                          ),
                        ],
                        if (store.location.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              store.location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}