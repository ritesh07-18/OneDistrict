import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/screens/grocery_shop_detail_screen.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';

/// Grocery landing page shown as the "Grocery" tab in the bottom navigation.
/// Lists all active stores and keeps the cart bar pinned at the bottom.
class GroceryHomeScreen extends StatefulWidget {
  const GroceryHomeScreen({super.key});

  @override
  State<GroceryHomeScreen> createState() => _GroceryHomeScreenState();
}

class _GroceryHomeScreenState extends State<GroceryHomeScreen> {
  List<GroceryStore> _stores = [];
  List<PromoCampaign> _campaigns = [];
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
      _loadCampaigns();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Future<void> _loadCampaigns() async {
    try {
      final campaigns = await PromoService.fetchActiveCampaigns();
      if (!mounted) return;
      setState(() => _campaigns = campaigns);
    } catch (_) {
      // Non-fatal: the promotions rail simply stays hidden.
    }
  }

  Future<void> _openCampaign(PromoCampaign c) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CampaignSheet(campaign: c),
    );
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
          if (_campaigns.isNotEmpty)
            _CampaignRail(campaigns: _campaigns, onTap: _openCampaign),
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

/// Horizontal rail of active promotion campaigns shown above the store list.
class _CampaignRail extends StatelessWidget {
  final List<PromoCampaign> campaigns;
  final ValueChanged<PromoCampaign> onTap;
  const _CampaignRail({required this.campaigns, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 152,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        itemCount: campaigns.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final c = campaigns[i];
          return GestureDetector(
            onTap: () => onTap(c),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 300,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (c.imageUrl.isNotEmpty)
                      ListingNetworkImage(
                        imageUrl: firstImageUrl(c.imageUrl) ?? c.imageUrl,
                        reqWidth: 600,
                        reqHeight: 300,
                        placeholderIcon: Icons.local_offer,
                        errorIcon: Icons.local_offer,
                        iconSize: 32,
                        fit: BoxFit.cover,
                      )
                    else
                      const ColoredBox(color: Color(0xFF2563EB)),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.65),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (c.headline.isNotEmpty)
                            Text(
                              c.headline,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16),
                            ),
                          if (c.name.isNotEmpty)
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Bottom sheet with a campaign's copy and (when linked) its coupon code.
class _CampaignSheet extends StatefulWidget {
  final PromoCampaign campaign;
  const _CampaignSheet({required this.campaign});

  @override
  State<_CampaignSheet> createState() => _CampaignSheetState();
}

class _CampaignSheetState extends State<_CampaignSheet> {
  bool _loading = false;
  String _code = '';
  String _couponName = '';

  @override
  void initState() {
    super.initState();
    final id = widget.campaign.couponId;
    if (id != null) _loadCoupon(id);
  }

  Future<void> _loadCoupon(int id) async {
    setState(() => _loading = true);
    try {
      final brief = await PromoService.fetchCouponBrief(id);
      if (!mounted) return;
      setState(() {
        _code = brief?['code']?.toString() ?? '';
        _couponName = brief?['name']?.toString() ?? '';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$_code copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final c = widget.campaign;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (c.imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: ListingNetworkImage(
                    imageUrl: firstImageUrl(c.imageUrl) ?? c.imageUrl,
                    reqWidth: 800,
                    reqHeight: 400,
                    placeholderIcon: Icons.local_offer,
                    errorIcon: Icons.local_offer,
                    iconSize: 40,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.headline.isNotEmpty ? c.headline : c.name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  if (c.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(c.description, style: const TextStyle(fontSize: 14)),
                  ],
                  if (_loading) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 2),
                  ],
                  if (_code.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color:
                                const Color(0xFF16A34A).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.local_offer,
                              size: 18, color: Color(0xFF16A34A)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('promo_coupon_code'),
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.grey[600]),
                                ),
                                Text(
                                  _code,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1),
                                ),
                                if (_couponName.isNotEmpty)
                                  Text(
                                    _couponName,
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[600]),
                                  ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _copy,
                            icon: const Icon(Icons.copy, size: 16),
                            label: Text(tr('promo_copy')),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (c.terms.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      c.terms,
                      style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}