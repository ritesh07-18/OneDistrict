import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_price_text.dart';

/// Admin: full product inventory for a store (add / edit / delete).
/// Products are read from the base `grocery_products` table so hidden and
/// unavailable items are visible too.
class GroceryProductsScreen extends StatefulWidget {
  final GroceryStore store;
  const GroceryProductsScreen({super.key, required this.store});

  @override
  State<GroceryProductsScreen> createState() => _GroceryProductsScreenState();
}

class _GroceryProductsScreenState extends State<GroceryProductsScreen> {
  List<GroceryProduct> _products = [];
  Map<int, String> _categoryNames = {};
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        GroceryService.fetchAllProductsAdmin(widget.store.id),
        GroceryService.fetchCategories(widget.store.id),
      ]);
      final cats = results[1] as List<GroceryCategory>;
      if (!mounted) return;
      setState(() {
        _products = results[0] as List<GroceryProduct>;
        _categoryNames = {for (final c in cats) c.id: c.name};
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

  Future<void> _openForm(GroceryProduct? product) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => GroceryProductFormScreen(store: widget.store, product: product),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
          content: Text(product == null ? tr('od_product_saved') : tr('od_product_saved')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF2563EB),
        ));
      _load();
    }
  }

  Future<void> _deleteProduct(GroceryProduct product) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_delete_product_title')),
        content: Text(tr('od_delete_product_confirm')),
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
      await GroceryService.deleteProduct(product.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
          content: Text(tr('od_product_deleted')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFEF4444),
        ));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)), backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text('${widget.store.name} \u00b7 ${tr('od_products')}'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(null),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(tr('od_add_product')),
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.productGrid()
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
              : _products.isEmpty
                  ? Center(child: Text(tr('od_no_products'), style: const TextStyle(color: Colors.grey)))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        itemCount: _products.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final p = _products[i];
                          return _ProductAdminCard(
                            product: p,
                            categoryName: p.categoryId == null ? '' : (_categoryNames[p.categoryId] ?? ''),
                            onTap: () => _openForm(p),
                            onDelete: () => _deleteProduct(p),
                          );
                        },
                      ),
                    ),
    );
  }
}

class _ProductAdminCard extends StatelessWidget {
  final GroceryProduct product;
  final String categoryName;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _ProductAdminCard({required this.product, required this.categoryName, required this.onTap, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final imageUrl = product.imageUrl;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 52,
                height: 52,
                child: imageUrl.isNotEmpty
                    ? ListingNetworkImage(
                        imageUrl: firstImageUrl(imageUrl) ?? imageUrl,
                        reqWidth: 100,
                        reqHeight: 100,
                        placeholderIcon: productFallbackIcon(product.name),
                        errorIcon: productFallbackIcon(product.name),
                        iconSize: 22,
                        fit: BoxFit.cover,
                      )
                    : _thumbFallback(product.name),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: GroceryPrice(
                          price: product.price,
                          mrp: product.mrp,
                          unit: product.unit,
                          priceSize: 12.5,
                          priceWeight: FontWeight.w400,
                          showUnit: true,
                          showPercent: true,
                        ),
                      ),
                      if (product.brand.isNotEmpty)
                        Flexible(
                          child: Text(' · ${product.brand}',
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: Color(0xFF2563EB))),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _chip(context, categoryName.isNotEmpty ? categoryName : tr('od_none'), const Color(0xFF2563EB)),
                      _chip(context,
                          product.inStock ? tr('od_in_stock') : tr('od_out_of_stock'),
                          product.inStock ? const Color(0xFF16A34A) : const Color(0xFFF59E0B)),
                      _chip(context,
                          product.isAvailable ? tr('od_available') : tr('od_not_available'),
                          product.isAvailable ? const Color(0xFF16A34A) : const Color(0xFFEF4444)),
                      if (product.isHidden)
                        _chip(context, tr('od_hidden'), Colors.grey),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFEF4444)),
              tooltip: tr('od_delete'),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _thumbFallback(String productName) {
    return Container(
      color: const Color(0xFF2563EB).withValues(alpha: 0.1),
      child: Icon(productFallbackIcon(productName), color: const Color(0xFF2563EB), size: 26),
    );
  }

  Widget _chip(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color)),
    );
  }
}

/// Add / edit form for a single product. Creates categories on the fly when a
/// new category name is provided.
class GroceryProductFormScreen extends StatefulWidget {
  final GroceryStore store;
  final GroceryProduct? product;
  const GroceryProductFormScreen({super.key, required this.store, this.product});

  @override
  State<GroceryProductFormScreen> createState() => _GroceryProductFormScreenState();
}

class _GroceryProductFormScreenState extends State<GroceryProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _mrpCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _sortCtrl;
  late final TextEditingController _newCategoryCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _hsnCtrl;
  late final TextEditingController _costCtrl;
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  String _imageUrl = '';
  List<GroceryCategory> _categories = [];
  List<CatalogItem> _suggestions = [];
  Timer? _suggestDebounce;
  int _selectedCategoryId = -1;
  bool _inStock = true;
  bool _available = true;
  bool _hidden = false;
  bool _saving = false;

  bool get _editing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _priceCtrl = TextEditingController(text: p != null ? p.price.toStringAsFixed(0) : '');
    _mrpCtrl = TextEditingController(
        text: (p != null && p.mrp > 0) ? p.mrp.toStringAsFixed(0) : '');
    _unitCtrl = TextEditingController(text: p?.unit ?? '');
    _brandCtrl = TextEditingController(text: p?.brand ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _imageUrl = p?.imageUrl ?? '';
    _sortCtrl = TextEditingController(text: p != null ? '${p.sortOrder}' : '0');
    _newCategoryCtrl = TextEditingController();
    _gstCtrl = TextEditingController(
        text: (p != null && p.gstRate > 0) ? _numText(p.gstRate) : '');
    _hsnCtrl = TextEditingController(text: p?.hsnCode ?? '');
    _costCtrl = TextEditingController(
        text: (p != null && p.costPrice > 0) ? _numText(p.costPrice) : '');
    _inStock = p?.inStock ?? true;
    _available = p?.isAvailable ?? true;
    _hidden = p?.isHidden ?? false;
    _selectedCategoryId = p?.categoryId ?? -1;
    GroceryService.fetchCategories(widget.store.id).then((cats) {
      if (mounted) setState(() => _categories = cats);
    }).catchError((_) {
      if (mounted) setState(() => _categories = []);
    });
  }

  @override
  void dispose() {
    _suggestDebounce?.cancel();
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _mrpCtrl.dispose();
    _unitCtrl.dispose();
    _brandCtrl.dispose();
    _descCtrl.dispose();
    _sortCtrl.dispose();
    _newCategoryCtrl.dispose();
    _gstCtrl.dispose();
    _hsnCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  static String _numText(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  void _onNameChanged(String value) {
    _suggestDebounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      if (_suggestions.isNotEmpty) setState(() => _suggestions = []);
      return;
    }
    _suggestDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final results = await GroceryService.searchCatalogSuggestions(q);
        if (!mounted) return;
        // Only show results still matching the current text.
        if (q == _nameCtrl.text.trim()) {
          setState(() => _suggestions = results);
        }
      } catch (_) {
        // Suggestions are a convenience; failures are silently ignored.
      }
    });
  }

  void _applySuggestion(CatalogItem item) {
    _suggestDebounce?.cancel();
    _nameCtrl.text = item.name;
    if (_priceCtrl.text.trim().isEmpty && item.suggestedPrice > 0) {
      _priceCtrl.text = item.suggestedPrice.toStringAsFixed(0);
    }
    if (_mrpCtrl.text.trim().isEmpty && item.suggestedMrp > 0) {
      _mrpCtrl.text = item.suggestedMrp.toStringAsFixed(0);
    }
    if (_unitCtrl.text.trim().isEmpty && item.unit.isNotEmpty) {
      _unitCtrl.text = item.unit;
    }
    if (_brandCtrl.text.trim().isEmpty && item.brand.isNotEmpty) {
      _brandCtrl.text = item.brand;
    }
    setState(() => _suggestions = []);
  }

  Future<void> _pickImage() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final src = await showModalBottomSheet<ImageSource?>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(tr('od_pick_image')),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(tr('od_take_photo')),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (src == null) return;
    try {
      final picked = await _picker.pickImage(source: src, maxWidth: 2048, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _imageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)),
            backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  void _removeImage() {
    setState(() {
      _imageBytes = null;
      _imageUrl = '';
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      int? categoryId;
      final newCat = _newCategoryCtrl.text.trim();
      if (newCat.isNotEmpty) {
        categoryId = await GroceryService.createCategory(widget.store.id, newCat);
      } else if (_selectedCategoryId >= 0) {
        categoryId = _selectedCategoryId;
      }

      final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
      final mrpText = _mrpCtrl.text.trim();
      final mrp = mrpText.isEmpty ? null : double.tryParse(mrpText);
      final sort = int.tryParse(_sortCtrl.text.trim()) ?? 0;
      final gstRate = double.tryParse(_gstCtrl.text.trim()) ?? 0;
      final costPrice = double.tryParse(_costCtrl.text.trim()) ?? 0;
      final hsnCode = _hsnCtrl.text.trim();

      var imageUrl = _imageUrl;
      if (_imageBytes != null) {
        imageUrl = await GroceryService.uploadProductImage(_imageBytes!);
      }

      if (_editing) {
        await GroceryService.updateProduct(
          widget.product!.id,
          name: _nameCtrl.text.trim(),
          price: price,
          mrp: mrp,
          unit: _unitCtrl.text.trim(),
          brand: _brandCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: imageUrl,
          inStock: _inStock,
          isAvailable: _available,
          isHidden: _hidden,
          sortOrder: sort,
          categoryId: categoryId,
          gstRate: gstRate,
          hsnCode: hsnCode,
          costPrice: costPrice,
        );
      } else {
        await GroceryService.createProduct(
          storeId: widget.store.id,
          name: _nameCtrl.text.trim(),
          price: price,
          mrp: mrp,
          unit: _unitCtrl.text.trim(),
          brand: _brandCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: imageUrl,
          inStock: _inStock,
          isAvailable: _available,
          isHidden: _hidden,
          sortOrder: sort,
          categoryId: categoryId,
          gstRate: gstRate,
          hsnCode: hsnCode,
          costPrice: costPrice,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)),
            backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(_editing ? tr('od_edit_product') : tr('od_add_product')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameCtrl,
              onChanged: _onNameChanged,
              decoration: _in(tr('od_product_name'), Icons.label_outline),
              validator: (v) => (v == null || v.trim().isEmpty) ? tr('od_field_required') : null,
            ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(tr('od_product_suggestions'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
              ),
              const SizedBox(height: 4),
              Column(
                children: [
                  for (final s in _suggestions)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      leading: const Icon(Icons.lightbulb_outline, size: 20, color: Color(0xFF2563EB)),
                      title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                      subtitle: (s.suggestedPrice > 0 || s.suggestedMrp > 0 || s.unit.isNotEmpty)
                          ? Text(
                              [if (s.suggestedMrp > s.suggestedPrice && s.suggestedMrp > 0)
                                 'MRP ${s.suggestedMrp.toStringAsFixed(0)}',
                               if (s.suggestedPrice > 0) '₹${s.suggestedPrice.toStringAsFixed(0)}',
                               if (s.unit.isNotEmpty) s.unit, if (s.brand.isNotEmpty) s.brand]
                                  .join(' · '),
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            )
                          : null,
                      onTap: () => _applySuggestion(s),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      tileColor: Theme.of(context).colorScheme.surface,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: _in(tr('od_product_price'), Icons.currency_rupee),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return tr('od_field_required');
                      if (double.tryParse(v.trim()) == null) return tr('od_invalid_price');
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _unitCtrl,
                    decoration: _in(tr('od_product_unit'), Icons.square_foot),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mrpCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: _in(tr('od_product_mrp'), Icons.sell_outlined).copyWith(
                helperText: tr('od_product_mrp_hint'),
                helperStyle: const TextStyle(fontSize: 11.5),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null; // optional
                final parsed = double.tryParse(t);
                if (parsed == null) return tr('od_invalid_price');
                final price = double.tryParse(_priceCtrl.text.trim());
                if (price != null && parsed < price) return tr('od_mrp_below_price');
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _gstCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: _in(tr('od_product_gst'), Icons.percent).copyWith(
                      helperText: tr('od_product_gst_hint'),
                      helperStyle: const TextStyle(fontSize: 11.5),
                    ),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return null;
                      final parsed = double.tryParse(t);
                      if (parsed == null || parsed < 0 || parsed > 50) {
                        return tr('od_invalid_price');
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: _in(tr('od_product_cost'), Icons.inventory_2_outlined).copyWith(
                      helperText: tr('od_product_cost_hint'),
                      helperStyle: const TextStyle(fontSize: 11.5),
                    ),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return null;
                      if (double.tryParse(t) == null) return tr('od_invalid_price');
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _hsnCtrl,
              decoration: _in(tr('od_product_hsn'), Icons.confirmation_number_outlined),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brandCtrl,
              decoration: _in(tr('od_product_brand'), Icons.branding_watermark_outlined),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _selectedCategoryId,
              decoration: _in(tr('od_product_category'), Icons.category_outlined),
              items: [
                DropdownMenuItem<int>(value: -1, child: Text('${tr('od_none')} \u2014')),
                for (final c in _categories) DropdownMenuItem<int>(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _selectedCategoryId = v ?? -1),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _newCategoryCtrl,
              decoration: _in(tr('od_new_category'), Icons.create_new_folder_outlined),
            ),
            const SizedBox(height: 12),
            _imageField(tr),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: _in(tr('od_product_description'), Icons.description_outlined),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _sortCtrl,
              keyboardType: TextInputType.number,
              decoration: _in(tr('od_sort_order'), Icons.sort),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _inStock,
              onChanged: (v) => setState(() => _inStock = v),
              title: Text(tr('od_in_stock')),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              activeTrackColor: const Color(0xFF16A34A),
            ),
            SwitchListTile(
              value: _available,
              onChanged: (v) => setState(() => _available = v),
              title: Text(tr('od_available')),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              activeTrackColor: const Color(0xFF16A34A),
            ),
            SwitchListTile(
              value: _hidden,
              onChanged: (v) => setState(() => _hidden = v),
              title: Text(tr('od_hidden')),
              subtitle: Text(tr('od_hidden_note'), style: const TextStyle(fontSize: 12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              activeTrackColor: Colors.grey,
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(color: Colors.white))
                    : const Icon(Icons.save_outlined),
                label: Text(tr('save_changes'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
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
    );
  }

  Widget _imageField(String Function(String) tr) {
    final hasImage = _imageBytes != null || _imageUrl.isNotEmpty;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('od_product_image'),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _saving ? null : _pickImage,
          child: Container(
            height: 170,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      _imageBytes != null
                          ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                          : ListingNetworkImage(
                              imageUrl: firstImageUrl(_imageUrl) ?? _imageUrl,
                              placeholderIcon: Icons.image_outlined,
                              errorIcon: Icons.image_outlined,
                              iconSize: 40,
                              fit: BoxFit.cover,
                            ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Material(
                          color: Colors.black54,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _saving ? null : _removeImage,
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.close, size: 18, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.photo_library_outlined, size: 15, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(tr('od_change_image'),
                                  style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.add_photo_alternate_outlined, size: 42, color: Color(0xFF2563EB)),
                      const SizedBox(height: 8),
                      Text(tr('od_add_image'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF2563EB))),
                      const SizedBox(height: 3),
                      Text(tr('od_pick_image'),
                          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  InputDecoration _in(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      labelText: hint,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );
  }
}