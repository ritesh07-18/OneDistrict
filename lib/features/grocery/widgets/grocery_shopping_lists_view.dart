import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/screens/grocery_shopping_list_detail_screen.dart';

enum _DateFilter { today, week, all }

/// Reusable list-request browser with search, status and date filters.
/// Used by the store-owner screen (scoped to one store) and the admin
/// all-stores screen (`storeId == null`). Delete is visible to admins only.
class GroceryShoppingListsView extends StatefulWidget {
  final int? storeId;
  const GroceryShoppingListsView({super.key, this.storeId});

  @override
  State<GroceryShoppingListsView> createState() => _GroceryShoppingListsViewState();
}

class _GroceryShoppingListsViewState extends State<GroceryShoppingListsView> {
  List<GroceryListRequest> _all = [];
  bool _loading = true;
  String _search = '';
  String? _status;
  _DateFilter _date = _DateFilter.all;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = widget.storeId != null
          ? await GroceryService.fetchStoreListRequests(widget.storeId!)
          : await GroceryService.fetchAllListRequests();
      if (mounted) _all = data;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<GroceryListRequest> get _filtered {
    final q = _search.trim().toLowerCase();
    final now = DateTime.now();
    return _all.where((r) {
      if (_status != null && r.status != _status) return false;
      if (_date == _DateFilter.today) {
        if (r.createdAt.year != now.year || r.createdAt.month != now.month || r.createdAt.day != now.day) {
          return false;
        }
      } else if (_date == _DateFilter.week) {
        if (r.createdAt.isBefore(now.subtract(const Duration(days: 7)))) return false;
      }
      if (q.isEmpty) return true;
      return r.customerName.toLowerCase().contains(q) ||
          r.customerPhone.toLowerCase().contains(q) ||
          '${r.id}'.contains(q) ||
          r.storeName.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openDetail(GroceryListRequest r) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => GroceryShoppingListDetailScreen(req: r)),
    );
    if (changed == true) _load();
  }

  Future<void> _confirmDelete(GroceryListRequest r) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('od_list_delete_title')),
        content: Text(tr('od_list_delete_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(tr('delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await GroceryService.deleteListRequest(r.id);
      if (!mounted) return;
      // Remove locally immediately, then re-fetch from Supabase so the
      // success message is only shown after the record is really gone.
      setState(() => _all.removeWhere((e) => e.id == r.id));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('od_list_deleted'))));
      _load();
    } catch (e) {
      debugPrint('Delete shopping list failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('od_list_delete_failed'))));
      }
    }
  }

  String _statusLabel(String s) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    switch (s) {
      case 'pending':
        return tr('od_list_pending');
      case 'reviewed':
        return tr('od_list_reviewed');
      case 'fulfilled':
        return tr('od_list_fulfilled');
      case 'cancelled':
        return tr('od_list_cancelled');
      default:
        return s;
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'pending':
        return AppColors.statusPending(context);
      case 'reviewed':
        return AppColors.statusReviewed(context);
      case 'fulfilled':
        return AppColors.statusFulfilled(context);
      case 'cancelled':
        return AppColors.statusCancelled(context);
      default:
        return AppColors.statusDefault(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final results = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 250), () {
                if (mounted) setState(() => _search = v);
              });
            },
            decoration: InputDecoration(
              hintText: tr('od_search_lists'),
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              _FilterChip(
                label: tr('od_all'),
                selected: _status == null,
                onTap: () => setState(() => _status = null),
              ),
              for (final s in const ['pending', 'reviewed', 'fulfilled', 'cancelled']) ...[
                const SizedBox(width: 8),
                _FilterChip(
                  label: _statusLabel(s),
                  selected: _status == s,
                  onTap: () => setState(() => _status = s),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              SegmentedButton<_DateFilter>(
                segments: [
                  ButtonSegment(value: _DateFilter.today, label: Text(tr('od_filter_today'))),
                  ButtonSegment(value: _DateFilter.week, label: Text(tr('od_filter_week'))),
                  ButtonSegment(value: _DateFilter.all, label: Text(tr('od_filter_all'))),
                ],
                selected: {_date},
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onSelectionChanged: (s) => setState(() => _date = s.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? OneDistrictShimmerSkeleton.list()
              : results.isEmpty
                  ? Center(
                      child: Text(
                        tr('od_empty_admin_lists'),
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _reqCard(results[i]),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _reqCard(GroceryListRequest r) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(r),
        child: Row(
          children: [
            if (r.imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
                child: ListingNetworkImage(
                  imageUrl: firstImageUrl(r.imageUrl) ?? r.imageUrl,
                  reqWidth: 200,
                  reqHeight: 200,
                  placeholderIcon: Icons.image_not_supported,
                  errorIcon: Icons.image_not_supported,
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
                ),
              )
            else
              SizedBox(width: 76, height: 76, child: Icon(Icons.image_not_supported, color: scheme.onSurfaceVariant)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.customerName.isNotEmpty ? r.customerName : r.customerPhone,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: scheme.onSurface),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.statusTint(context, _statusColor(r.status)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _statusLabel(r.status),
                            style: TextStyle(
                              fontSize: 11,
                              color: _statusColor(r.status),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (r.storeName.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text('@ ${r.storeName}', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                    if (r.note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(r.note, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      '${DateFormat('dd MMM, hh:mm a').format(r.createdAt)}  ·  #${r.id}',
                      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            if (GroceryService.isAdmin)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                tooltip: tr('od_list_delete_title'),
                onPressed: () => _confirmDelete(r),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? scheme.onPrimary : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}