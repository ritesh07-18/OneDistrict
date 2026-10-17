import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/providers/grocery_cart_provider.dart';
import 'package:onedistrict/features/grocery/screens/grocery_storefront_screen.dart';

/// Lets the customer adjust a still-pending order (status PENDING_STORE_APPROVAL).
class EditOrderScreen extends StatefulWidget {
  final GroceryOrder order;
  const EditOrderScreen({super.key, required this.order});

  @override
  State<EditOrderScreen> createState() => _EditOrderScreenState();
}

class _EditOrderScreenState extends State<EditOrderScreen> {
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  List<GroceryProduct> _products = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _addressCtrl.text = widget.order.deliveryAddress;
    _landmarkCtrl.text = widget.order.deliveryLandmark;
    _instructionsCtrl.text = widget.order.deliveryInstructions;
    _load();
  }

  Future<void> _load() async {
    try {
      final products = await GroceryService.fetchProducts(widget.order.storeId);
      if (!mounted) return;
      final byId = {for (final p in products) p.id: p};
      final cart = context.read<GroceryCartProvider>();
      cart.replaceAll([
        for (final it in widget.order.items)
          if (byId.containsKey(it.productId) && byId[it.productId]!.orderable)
            CartItem(product: byId[it.productId]!, qty: it.qty),
      ]);
      setState(() {
        _products = products;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)), backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  List<GroceryProduct> get _filtered {
    final term = _searchCtrl.text.trim().toLowerCase();
    return _products.where((p) => term.isEmpty || p.name.toLowerCase().contains(term)).toList();
  }

  Future<void> _save() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final cart = context.read<GroceryCartProvider>();
    if (cart.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Add at least one item'), backgroundColor: Color(0xFFEF4444)),
      );
      return;
    }
    if (_landmarkCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(tr('od_field_required')), backgroundColor: const Color(0xFFEF4444)),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await GroceryService.editOrder(
        widget.order.id,
        items: cart.items,
        address: _addressCtrl.text.trim(),
        landmark: _landmarkCtrl.text.trim(),
        instructions: _instructionsCtrl.text.trim(),
      );
      cart.clear();
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Order updated'), behavior: SnackBarBehavior.floating),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      String msg = e is GroceryException && GroceryService.errorKeyFor(e.code) != null
          ? tr(GroceryService.errorKeyFor(e.code)!)
          : tr('error_generic');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(msg), backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  @override
  void dispose() {
    context.read<GroceryCartProvider>().clear();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _instructionsCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final cart = context.watch<GroceryCartProvider>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_edit_order')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _loading
          ? const OneDistrictBagLoaderScreen()
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search items...',
                      prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF2563EB)),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.62,
                    ),
                    itemCount: _filtered.length,
                    itemBuilder: (context, i) => GroceryProductCard(product: _filtered[i]),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black12, offset: Offset(0, -2))],
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _addressCtrl,
                          maxLines: 2,
                          decoration: _inputDecoration(tr('delivery_address'), Icons.location_on),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _landmarkCtrl,
                          decoration: _inputDecoration(tr('od_landmark'), Icons.place_outlined),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _instructionsCtrl,
                          decoration: _inputDecoration(tr('od_delivery_instructions'), Icons.notes),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(color: Colors.white))
                                : const Icon(Icons.save),
                            label: Text(
                              '${tr('save_changes')} \u00b7 ${cart.totalQty} ${tr('cart_items')}',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF2563EB), size: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}