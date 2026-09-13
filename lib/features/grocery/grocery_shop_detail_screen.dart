import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../../core/services/grocery_service.dart';
import '../../core/widgets/responsive_content.dart';
import 'models.dart';
import 'grocery_storefront.dart';

class GroceryShopDetailScreen extends StatefulWidget {
  final int shopId;
  final String shopName;
  const GroceryShopDetailScreen({super.key, required this.shopId, required this.shopName});

  @override
  State<GroceryShopDetailScreen> createState() => _GroceryShopDetailScreenState();
}

class _GroceryShopDetailScreenState extends State<GroceryShopDetailScreen> {
  GroceryStore? _store;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = await GroceryService.fetchStore(widget.shopId);
    if (!mounted) return;
    setState(() {
      _store = store;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final store = _store;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(store?.name.isNotEmpty == true ? store!.name : widget.shopName),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ResponsiveContent(
        maxWidth: 1300,
        child: _loading
          ? const Center(child: CircularProgressIndicator())
          : store == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.storefront, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(tr('no_products'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(tr('check_later'), style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _load, child: Text(tr('retry'))),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(child: GroceryStorefront(store: store, showHeader: false)),
                    GroceryCartBar(store: store),
                  ],
                ),
      ),
    );
  }
}