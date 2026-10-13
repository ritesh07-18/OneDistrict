import 'package:flutter/material.dart';
import 'dart:async';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/providers/grocery_cart_provider.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_price_text.dart';
import 'package:onedistrict/features/grocery/screens/my_orders_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_list_upload_screen.dart';
import 'package:onedistrict/features/grocery/screens/checkout_screen.dart';
import 'package:onedistrict/features/location/utils/map_links.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';

/// Catalogue storefront for a grocery store. Used inline inside the home "G"
/// tab and as the body of the full-page store — same component, two contexts.
class GroceryStorefront extends StatefulWidget {
  final GroceryStore store;
  final bool showHeader;
  /// When false the catalogue is shrink-wrapped so an outer scrollable (home
  /// G-tab) owns scrolling; when true it scrolls inside bounded space (store page).
  final bool scrollable;
  const GroceryStorefront({
    super.key,
    required this.store,
    this.showHeader = true,
    this.scrollable = true,
  });

  @override
  State<GroceryStorefront> createState() => _GroceryStorefrontState();
}

class _GroceryStorefrontState extends State<GroceryStorefront> {
  static const int _pageSize = 24;
  List<GroceryProduct> _products = [];
  List<GroceryCategory> _categories = [];
  int? _selectedCategoryId;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String _error = '';
  final TextEditingController _search = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _load();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await GroceryService.fetchCategories(widget.store.id);
      if (!mounted) return;
      setState(() => _categories = cats);
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
      _products = [];
      _hasMore = false;
    });
    try {
      final page = await _fetchPage(0);
      if (!mounted) return;
      setState(() {
        _products = page.items;
        _hasMore = page.hasMore;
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

  Future<({List<GroceryProduct> items, bool hasMore})> _fetchPage(int offset) async {
    // Request one extra row to detect whether more pages exist.
    final data = await GroceryService.fetchProducts(
      widget.store.id,
      categoryId: _selectedCategoryId,
      search: _search.text.trim(),
      offset: offset,
      limit: _pageSize + 1,
    );
    final hasMore = data.length > _pageSize;
    return (items: hasMore ? data.sublist(0, _pageSize) : data, hasMore: hasMore);
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _fetchPage(_products.length);
      if (!mounted) return;
      setState(() {
        _products.addAll(page.items);
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showHeader) ...[
          _StoreHeader(store: widget.store),
          if (widget.store.hasCoordinates) ...[
            const SizedBox(height: 12),
            LocationMapPreview(
              latitude: widget.store.latitude!,
              longitude: widget.store.longitude!,
              height: 150,
              onTap: () => MapLinks.openPlace(
                widget.store.latitude!,
                widget.store.longitude!,
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: GroceryService.orderingEnabled
                ? const Color(0xFF16A34A).withValues(alpha: 0.08)
                : const Color(0xFF2563EB).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: GroceryService.orderingEnabled
                  ? const Color(0xFF16A34A).withValues(alpha: 0.25)
                  : const Color(0xFF2563EB).withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                GroceryService.orderingEnabled ? Icons.delivery_dining : Icons.schedule,
                size: 18,
                color: GroceryService.orderingEnabled ? const Color(0xFF16A34A) : const Color(0xFF2563EB),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  GroceryService.orderingEnabled
                      ? tr('od_delivery_note')
                      : tr('od_coming_soon'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SearchField(controller: _search, onChanged: _onSearchChanged),
            ),
            const SizedBox(width: 8),
            _QuickActionButton(
              icon: Icons.upload_file,
              label: tr('od_shopping_list'),
              color: const Color(0xFF16A34A),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => GroceryListUploadScreen(store: widget.store)),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MyOrdersScreen())),
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB).withValues(alpha: 0.1),
                minimumSize: const Size.square(48),
              ),
              icon: const Icon(Icons.receipt_long, color: Color(0xFF2563EB)),
              tooltip: 'My Orders',
            ),
          ],
        ),
        if (_categories.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CategoryChip(
                  label: tr('od_all'),
                  selected: _selectedCategoryId == null,
                  onTap: () {
                    setState(() => _selectedCategoryId = null);
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                for (final c in _categories) ...[
                  _CategoryChip(
                    label: c.name,
                    selected: _selectedCategoryId == c.id,
                    onTap: () {
                      setState(() => _selectedCategoryId = c.id);
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_loading)
          const SizedBox(height: 200, child: OneDistrictBagLoaderScreen())
        else if (_error.isNotEmpty)
          _ErrorState(onRetry: _load)
        else if (_products.isEmpty)
          _EmptyState(onRetry: _load)
        else if (!widget.scrollable)
          RefreshIndicator(onRefresh: _load, child: _buildGrid())
        else
          Expanded(child: RefreshIndicator(onRefresh: _load, child: _buildGrid())),
      ],
    );
  }

  Widget _buildGrid() {
    return CustomScrollView(
      shrinkWrap: !widget.scrollable,
      physics: widget.scrollable
          ? const AlwaysScrollableScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 175,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) =>
                  GroceryProductCard(product: _products[index], onAdded: _showAddedSnack),
              childCount: _products.length,
            ),
          ),
        ),
        if (_hasMore || _loadingMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _loadingMore
                  ? const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: OneDistrictThreeDotLoader(),
                      ),
                    )
                  : SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: _loadMore,
                        icon: const Icon(Icons.expand_more, size: 20),
                        label: Text(_moreLabel(context)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB).withValues(alpha: 0.12),
                          foregroundColor: const Color(0xFF2563EB),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
            ),
          ),
      ],
    );
  }

  String _moreLabel(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return '${tr('load_more')} (${_products.length})';
  }

  void _showAddedSnack() {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(tr('od_added_to_cart'), style: const TextStyle(color: Colors.white)),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF2563EB),
          action: SnackBarAction(
            label: tr('od_go_to_cart'),
            textColor: Colors.white,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => CheckoutScreen(store: widget.store)),
              );
            },
          ),
        ),
      );
  }
}

class _StoreHeader extends StatelessWidget {
  final GroceryStore store;
  const _StoreHeader({required this.store});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final imageUrl = store.imageUrl;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF60A5FA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 58,
              height: 58,
              child: imageUrl.isNotEmpty
                  ? ListingNetworkImage(
                      imageUrl: firstImageUrl(imageUrl) ?? imageUrl,
                      reqWidth: 120,
                      reqHeight: 120,
                      placeholderIcon: Icons.storefront,
                      errorIcon: Icons.storefront,
                      iconSize: 28,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      color: Colors.white24,
                      child: const Icon(Icons.storefront, color: Colors.white, size: 28),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: store.isOpen ? Colors.white.withValues(alpha: 0.22) : const Color(0xFFF87171),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        store.isOpen ? tr('od_open') : tr('od_closed'),
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (store.openingHours.isNotEmpty || store.closingHours.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.schedule, color: Colors.white70, size: 13),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                _hoursText(store),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          store.expectedDeliveryWindow,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ],
                ),
                if (store.location.isNotEmpty || store.hasCoordinates) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.white70, size: 13),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          store.location.isNotEmpty
                              ? store.location
                              : tr('location_not_specified'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _DirectionsChip(
                        label: tr('directions'),
                        onTap: () => MapLinks.openDirectionsTo(
                          latitude: store.latitude,
                          longitude: store.longitude,
                          address: store.location,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _hoursText(GroceryStore store) {
    final open = store.openingHours;
    final close = store.closingHours;
    if (open.isNotEmpty && close.isNotEmpty) return ': $open - $close';
    if (open.isNotEmpty) return ': $open';
    if (close.isNotEmpty) return ': $close';
    return '';
  }
}

/// Small white pill that opens turn-by-turn directions to the store.
class _DirectionsChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _DirectionsChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions, size: 14, color: Color(0xFF2563EB)),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _SearchField({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.6),
        ),
        boxShadow: [
          BoxShadow(
            blurRadius: 6,
            offset: const Offset(0, 1),
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: 'Search grocery items...',
          prefixIcon: Icon(Icons.search, size: 20, color: scheme.primary),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 180,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off, size: 44, color: scheme.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(tr('failed_to_load'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: scheme.onSurface)),
            const SizedBox(height: 8),
            TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('retry'))),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 180,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_basket_outlined, size: 44, color: scheme.onSurfaceVariant),
            const SizedBox(height: 10),
            Text('No items found', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: scheme.onSurface)),
            const SizedBox(height: 8),
            TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Refresh')),
          ],
        ),
      ),
    );
  }
}

class GroceryProductCard extends StatelessWidget {
  final GroceryProduct product;
  final VoidCallback? onAdded;
  const GroceryProductCard({super.key, required this.product, this.onAdded});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final scheme = Theme.of(context).colorScheme;
    final cart = context.watch<GroceryCartProvider>();
    final qty = cart.qtyOf(product);
    final imageUrl = product.imageUrl;

    void add() {
      cart.add(product);
      onAdded?.call();
    }

    return GestureDetector(
      onTap: () => showProductDetailDialog(context, product),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              blurRadius: 8,
              offset: const Offset(0, 2),
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withValues(alpha: 0.4)
                  : const Color(0x14000000),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image area absorbs whatever vertical space the fixed content
            // block below leaves inside the fixed grid extent, so the
            // unit/name/price/button always have room and never overflow.
            Expanded(
              child: !product.orderable
                  ? Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.event_busy, color: scheme.onSurfaceVariant, size: 30),
                          const SizedBox(height: 4),
                          Text(
                            tr('od_unavailable'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: imageUrl.isNotEmpty
                              ? ListingNetworkImage(
                                  imageUrl: firstImageUrl(imageUrl) ?? imageUrl,
                                  reqWidth: 200,
                                  reqHeight: 200,
                                  quality: 65,
                                  placeholderIcon: productFallbackIcon(product.name),
                                  errorIcon: productFallbackIcon(product.name),
                                  iconSize: 30,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: const Color(0xFFFB8C00).withValues(alpha: 0.12),
                                  child: Center(
                                    child: Icon(productFallbackIcon(product.name), color: const Color(0xFFFB8C00), size: 30),
                                  ),
                                ),
                        ),
                        Positioned(
                          top: 5,
                          left: 5,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: product.inStock ? const Color(0xFF22C55E) : const Color(0xFFF59E0B),
                              border: Border.all(color: scheme.surface, width: 1.5),
                            ),
                          ),
                        ),
                        if (qty > 0)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => cart.remove(product),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close, color: Colors.white, size: 13),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 6),
            if (product.unit.isNotEmpty) ...[
              Text(
                product.unit,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 1),
            ],
            Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 3),
            GroceryPrice(
              price: product.price,
              mrp: product.mrp,
              unit: product.unit,
              priceSize: 13,
              priceColor: scheme.onSurface,
            ),
            const SizedBox(height: 5),
            if (!GroceryService.orderingEnabled)
              SizedBox(
                height: 27,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      tr('od_coming_soon_short'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)),
                    ),
                  ),
                ),
              )
            else if (qty == 0)
              SizedBox(
                height: 27,
                child: OutlinedButton(
                  onPressed: product.orderable ? add : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.primary,
                    side: BorderSide(color: scheme.primary),
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                  child: Text(tr('add'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              )
            else
              Row(
                children: [
                  _QtyBtn(
                    icon: Icons.remove,
                    onTap: () => cart.decrement(product),
                    highlight: true,
                  ),
                  Expanded(
                    child: Text(
                      '$qty',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: scheme.primary),
                    ),
                  ),
                  _QtyBtn(icon: Icons.add, onTap: add, highlight: true),
                  const SizedBox(width: 10),
                  _QtyBtn(
                    icon: Icons.delete_outline,
                    color: AppColors.danger,
                    onTap: () => cart.remove(product),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;
  final bool highlight;
  const _QtyBtn({required this.icon, this.color, required this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFF2563EB);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 24,
        width: 24,
        decoration: BoxDecoration(
          color: highlight ? c : c.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 14, color: highlight ? Colors.white : c),
      ),
    );
  }
}

/// Shows a full product-detail popup with image, details and qty controls.
Future<void> showProductDetailDialog(BuildContext context, GroceryProduct product) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ProductDetailDialog(product: product),
  );
}

class _ProductDetailDialog extends StatelessWidget {
  final GroceryProduct product;
  const _ProductDetailDialog({required this.product});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final scheme = Theme.of(context).colorScheme;
    final cart = context.watch<GroceryCartProvider>();
    final qty = cart.qtyOf(product);
    final imageUrl = product.imageUrl;

    Color statusColor;
    String statusText;
    if (!product.isAvailable) {
      statusColor = Colors.grey;
      statusText = tr('od_unavailable');
    } else if (!product.inStock) {
      statusColor = const Color(0xFFF59E0B);
      statusText = tr('od_out_of_stock');
    } else {
      statusColor = const Color(0xFF16A34A);
      statusText = tr('od_in_stock');
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image + close button
            Stack(
              children: [
                SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: imageUrl.isNotEmpty
                      ? ListingNetworkImage(
                          imageUrl: firstImageUrl(imageUrl) ?? imageUrl,
                          reqWidth: 800,
                          reqHeight: 800,
                          resize: 'contain',
                          placeholderIcon: productFallbackIcon(product.name),
                          errorIcon: productFallbackIcon(product.name),
                          iconSize: 48,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: const Color(0xFFFB8C00).withValues(alpha: 0.12),
                          child: Center(
                            child: Icon(productFallbackIcon(product.name), color: const Color(0xFFFB8C00), size: 48),
                          ),
                        ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, color: Colors.white, size: 18),
                    ),
                  ),
                ),
              ],
            ),
            // Details scrollable
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(product.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    if (product.brand.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(product.brand, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Flexible(
                          child: GroceryPrice(
                            price: product.price,
                            mrp: product.mrp,
                            unit: product.unit,
                            priceSize: 20,
                            showUnit: true,
                            showPercent: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(statusText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: statusColor)),
                        ),
                      ],
                    ),
                    if (product.categoryName.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: [
                          _TagChip(label: product.categoryName, color: const Color(0xFF6366F1)),
                          if (product.subcategoryName.isNotEmpty)
                            _TagChip(label: product.subcategoryName, color: const Color(0xFF6366F1).withValues(alpha: 0.7)),
                        ],
                      ),
                    ],
                    if (product.description.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(product.description, style: TextStyle(fontSize: 13, height: 1.45, color: scheme.onSurfaceVariant)),
                    ],
                  ],
                ),
              ),
            ),
            // Qty controls
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.3))),
              ),
              child: qty == 0
                  ? SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: product.orderable
                            ? () { cart.add(product); }
                            : null,
                        icon: const Icon(Icons.add_shopping_cart, size: 18),
                        label: Text(tr('add'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        _QtyBtn(icon: Icons.remove, onTap: () => cart.decrement(product)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text('$qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                        _QtyBtn(icon: Icons.add, onTap: () => cart.add(product)),
                        const Spacer(),
                        _QtyBtn(
                          icon: Icons.delete_outline,
                          color: AppColors.danger,
                          onTap: () { cart.remove(product); Navigator.pop(context); },
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final Color color;
  const _TagChip({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      );
}

/// Bottom sticky bar: cart summary + CTA. Pushes CheckoutScreen when tapped.
class GroceryCartBar extends StatelessWidget {
  final GroceryStore store;
  const GroceryCartBar({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final scheme = Theme.of(context).colorScheme;
    final cart = context.watch<GroceryCartProvider>();
    if (cart.isEmpty) return const SizedBox.shrink();
    if (!GroceryService.orderingEnabled) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
        ),
        boxShadow: [
          BoxShadow(blurRadius: 10, offset: const Offset(0, -2), color: Colors.black.withValues(alpha: 0.12)),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cart.totalQty} ${tr('cart_items')}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                ),
                Text(
                  '\u20B9${cart.subtotal.toStringAsFixed(0)}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: scheme.primary),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CheckoutScreen(store: store),
                ),
              );
            },
            icon: const Icon(Icons.shopping_cart),
            label: Text(tr('view_cart')),
            style: ElevatedButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
          ),
          boxShadow: selected
              ? [BoxShadow(blurRadius: 5, color: scheme.primary.withValues(alpha: 0.3))]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}