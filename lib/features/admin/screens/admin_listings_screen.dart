import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/listings/screens/edit_listings_screen.dart';
import 'package:onedistrict/core/cache/cache_service.dart';
import 'package:onedistrict/features/listings/services/listing_expiry_service.dart';

class AdminListingsScreen extends StatefulWidget {
  const AdminListingsScreen({super.key});

  @override
  State<AdminListingsScreen> createState() => _AdminListingsScreenState();
}

class _AdminListingsScreenState extends State<AdminListingsScreen> {
  List<Map<String, dynamic>> allListings = [];
  List<Map<String, dynamic>> filteredListings = [];
  bool loading = true;
  bool error = false;
  String searchText = '';
  int _statusTab = 0; // 0=All, 1=Active, 2=Expiring Soon, 3=Expired, 4=Pending
  final Set<int> _actionLoadingIds = {};
  final Set<int> _selectedIds = {};
  bool _selectMode = false;

  String Function(String) get tr => Provider.of<LanguageProvider>(context).tr;
  String Function(String, Map<String, String>) get trWith => Provider.of<LanguageProvider>(context).trWith;
  String trCategory(String name) => Provider.of<LanguageProvider>(context).trCategory(name);

  static String _safeDate(String value) {
    if (value.length >= 10) {
      final s = value.substring(0, 10);
      if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(s)) return s;
    }
    return value;
  }

  @override
  void initState() {
    super.initState();
    loadListings();
  }

  Future<void> loadListings({bool silent = false}) async {
    if (!silent) setState(() { loading = true; error = false; });
    try {
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .order('created_at', ascending: false);
      allListings = data.map((e) => Map<String, dynamic>.from(e)).toList();
      applyFilter();
    } catch (_) {
      if (mounted) setState(() { loading = false; error = true; });
    }
  }

  void applyFilter() {
    setState(() {
      filteredListings = allListings.where((l) {
        // Status tab filter
        if (_statusTab > 0) {
          final expiryStatus = ListingExpiryService.getExpiryStatus(l);
          final listingStatus = l['status']?.toString() ?? 'pending';
          switch (_statusTab) {
            case 1:
              if (expiryStatus != 'active' || listingStatus != 'approved') return false;
              break;
            case 2:
              if (expiryStatus != 'expiring_soon') return false;
              break;
            case 3:
              if (expiryStatus != 'expired') return false;
              break;
            case 4:
              if (listingStatus != 'pending') return false;
              break;
          }
        }
        // Text search
        if (searchText.isNotEmpty) {
          final query = searchText.toLowerCase();
          final title = (l['title'] ?? '').toString().toLowerCase();
          final location = (l['location'] ?? '').toString().toLowerCase();
          final type = (l['type'] ?? '').toString().toLowerCase();
          final phone = (l['phone'] ?? '').toString();
          if (!title.contains(query) && !location.contains(query) && !type.contains(query) && !phone.contains(query)) {
            return false;
          }
        }
        return true;
      }).toList();
      loading = false;
    });
  }

  Map<String, int> get statusCounts {
    int total = allListings.length, active = 0, expiringSoon = 0, expired = 0, pending = 0;
    for (final l in allListings) {
      final listingStatus = l['status']?.toString() ?? 'pending';
      final s = ListingExpiryService.getExpiryStatus(l);
      if (s == 'expired') {
        expired++;
      } else if (s == 'expiring_soon') {
        expiringSoon++;
      } else if (listingStatus == 'pending') {
        pending++;
      } else {
        active++;
      }
    }
    return {'all': total, 'active': active, 'expiring_soon': expiringSoon, 'expired': expired, 'pending': pending};
  }

  Future<void> approveListing(int id) async {
    setState(() { _actionLoadingIds.add(id); });
    try {
      final listing = allListings.firstWhere((l) => l['id'] == id);
      if (listing['type'] == 'Property') {
        try {
          await Supabase.instance.client.from('properties').insert({
            'title': listing['title'],
            'type': 'Property',
            'location': listing['location'],
            'price': '0',
          });
        } catch (_) {}
      }
      await Supabase.instance.client
          .from('listings')
          .update({'status': 'approved'}).eq('id', id);
      CacheService.invalidateAll();
      loadListings(silent: true);
    } catch (_) {
    } finally {
      setState(() { _actionLoadingIds.remove(id); });
    }
  }

  Future<void> rejectListing(int id, {String? reason}) async {
    setState(() { _actionLoadingIds.add(id); });
    try {
      await Supabase.instance.client
          .from('listings')
          .update({'status': 'rejected', 'rejection_reason': reason}).eq('id', id);
      CacheService.invalidateAll();
      loadListings(silent: true);
    } catch (_) {
    } finally {
      setState(() { _actionLoadingIds.remove(id); });
    }
  }

  Future<void> toggleFeatured(int id, bool current) async {
    setState(() { _actionLoadingIds.add(id); });
    try {
      await Supabase.instance.client
          .from('listings')
          .update({'featured': !current}).eq('id', id);
      CacheService.invalidateAll();
      loadListings(silent: true);
    } catch (_) {
    } finally {
      setState(() { _actionLoadingIds.remove(id); });
    }
  }

  Future<void> renewListing(int id) async {
    setState(() { _actionLoadingIds.add(id); });
    try {
      final result = await ListingExpiryService.renewListing(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(result == true ? tr('renewed_30') : tr('could_not_renew'))),
        );
      }
      if (result == true) loadListings(silent: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('error_generic'))));
    } finally {
      if (mounted) setState(() { _actionLoadingIds.remove(id); });
    }
  }

  Future<void> bulkRenew() async {
    if (_selectedIds.isEmpty) return;
    final count = await ListingExpiryService.adminBulkRenew(_selectedIds.toList());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(trWith('bulk_renewed_count', {'count': '$count'}))),
      );
      setState(() { _selectedIds.clear(); _selectMode = false; });
      loadListings(silent: true);
    }
  }

  Future<void> deleteListing(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('remove_listing')),
        content: Text(tr('remove_listing_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() { _actionLoadingIds.add(id); });
    try {
      await Supabase.instance.client.from('listings').delete().eq('id', id);
      CacheService.invalidateAll();
      loadListings(silent: true);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('listing_removed'))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('failed_to_remove'))));
    } finally {
      if (mounted) setState(() { _actionLoadingIds.remove(id); });
    }
  }

  void showRejectDialog(int id) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('reject_listing')),
        content: TextField(controller: controller, maxLines: 3, decoration: InputDecoration(hintText: tr('rejection_reason'))),
        actions: [
          TextButton(onPressed: () { controller.dispose(); Navigator.pop(ctx); }, child: Text(tr('cancel'))),
          ElevatedButton(
            onPressed: () async {
              await rejectListing(id, reason: controller.text.trim());
              controller.dispose();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(tr('reject')),
          ),
        ],
      ),
    );
  }

  Widget _expiryBadge(Map<String, dynamic> listing) {
    final status = ListingExpiryService.getExpiryStatus(listing);
    final days = ListingExpiryService.daysUntilExpiry(listing);

    Color bgColor;
    Color textColor;
    String text;

    switch (status) {
      case 'expired':
        bgColor = Colors.red.shade50;
        textColor = Colors.red;
        text = tr('expired');
        break;
      case 'expiring_soon':
        bgColor = Colors.orange.shade50;
        textColor = Colors.orange.shade800;
        text = days != null ? (days == 0 ? 'Today' : '$days days') : 'Soon';
        break;
      case 'active':
        bgColor = const Color(0xFF16A34A).withValues(alpha: 0.08);
        textColor = const Color(0xFF16A34A);
        text = days != null ? '$days days' : 'Active';
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final counts = statusCounts;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('listing_management')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          if (_selectMode && _selectedIds.isNotEmpty)
            TextButton.icon(
              onPressed: bulkRenew,
              icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
              label: Text('${tr('renew')} (${_selectedIds.length})', style: const TextStyle(color: Colors.white, fontSize: 13)),
            ),
          IconButton(
            icon: Icon(_selectMode ? Icons.close : Icons.checklist, size: 22),
            onPressed: () => setState(() { _selectMode = !_selectMode; _selectedIds.clear(); }),
            tooltip: _selectMode ? tr('cancel') : tr('bulk_select'),
          ),
        ],
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : error
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.cloud_off, size: 60, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(tr('failed_to_load')),
                      const SizedBox(height: 16),
                      ElevatedButton(onPressed: loadListings, child: Text(tr('retry'))),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // Search
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        onChanged: (v) { searchText = v; applyFilter(); },
                        decoration: InputDecoration(
                          hintText: tr('search_hint_admin'),
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surface,
                        ),
                      ),
                    ),
                    // Expiry status tabs
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          _StatusTab(label: tr('all'), count: counts['all'] ?? 0, selected: _statusTab == 0, onTap: () { _statusTab = 0; applyFilter(); }),
                          const SizedBox(width: 6),
                          _StatusTab(label: tr('active'), count: counts['active'] ?? 0, selected: _statusTab == 1, onTap: () { _statusTab = 1; applyFilter(); }, color: const Color(0xFF16A34A)),
                          const SizedBox(width: 6),
                          _StatusTab(label: tr('expiring_soon'), count: counts['expiring_soon'] ?? 0, selected: _statusTab == 2, onTap: () { _statusTab = 2; applyFilter(); }, color: Colors.orange),
                          const SizedBox(width: 6),
                          _StatusTab(label: tr('expired'), count: counts['expired'] ?? 0, selected: _statusTab == 3, onTap: () { _statusTab = 3; applyFilter(); }, color: Colors.red),
                          const SizedBox(width: 6),
                          _StatusTab(label: tr('pending'), count: counts['pending'] ?? 0, selected: _statusTab == 4, onTap: () { _statusTab = 4; applyFilter(); }, color: Colors.grey),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Listings
                    Expanded(
                      child: filteredListings.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.search_off, size: 50, color: Colors.grey),
                                  const SizedBox(height: 8),
                                  Text(tr('no_listings_found'), style: const TextStyle(fontSize: 16)),
                                ],
                              ),
                            )
                          : ListView.builder(
                              itemCount: filteredListings.length,
                              itemBuilder: (context, index) {
                                final listing = filteredListings[index];
                                final id = listing['id'] is int ? listing['id'] : int.tryParse(listing['id'].toString()) ?? 0;
                                final status = listing['status']?.toString() ?? 'pending';
                                final isLoading = _actionLoadingIds.contains(id);
                                final isSelected = _selectedIds.contains(id);

                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  color: isSelected ? const Color(0xFF2563EB).withValues(alpha: 0.05) : null,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: _selectMode
                                            ? Checkbox(
                                                value: isSelected,
                                                onChanged: (v) {
                                                  setState(() {
                                                    if (v == true) {
                                                      _selectedIds.add(id);
                                                    } else {
                                                      _selectedIds.remove(id);
                                                    }
                                                  });
                                                },
                                              )
                                            : null,
                                        title: Text(listing['title'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                                        subtitle: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('${trCategory(listing['type']?.toString() ?? '')} \u2022 ${listing['location']}'),
                                            const SizedBox(height: 2),
                                            Wrap(
                                              spacing: 6,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                _expiryBadge(listing),
                                                Text(trWith('status_label', {'status': status}), style: const TextStyle(fontSize: 11)),
                                                if (listing['expires_at'] != null)
                                                  Text(
                                                    _safeDate(listing['expires_at'].toString()),
                                                    style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isLoading)
                                              const SizedBox(width: 24, height: 24, child: OneDistrictThreeDotLoader()),
                                            if (!isLoading) ...[
                                              IconButton(
                                                icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                                visualDensity: VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                                onPressed: () async {
                                                  final updated = await Navigator.push(
                                                    context,
                                                    MaterialPageRoute(builder: (_) => EditListingScreen(listing: listing)),
                                                  );
                                                  if (updated == true) loadListings(silent: true);
                                                },
                                              ),
                                              IconButton(
                                                icon: Icon(
                                                  listing['featured'] == true ? Icons.star : Icons.star_border,
                                                  color: Colors.amber, size: 20,
                                                ),
                                                visualDensity: VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                                onPressed: () => toggleFeatured(id, listing['featured'] ?? false),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      // Action buttons for pending/rejected
                                      if (status == 'pending' || status == 'rejected')
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            children: [
                                              Container(
                                                decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.12), shape: BoxShape.circle),
                                                child: IconButton(
                                                  icon: const Icon(Icons.check, color: Color(0xFF16A34A), size: 20),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                                  tooltip: tr('approve'),
                                                  onPressed: () => approveListing(id),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.12), shape: BoxShape.circle),
                                                child: IconButton(
                                                  icon: const Icon(Icons.close, color: Colors.red, size: 20),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                                  tooltip: tr('reject'),
                                                  onPressed: () => showRejectDialog(id),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      // Action buttons for approved
                                      if (status == 'approved')
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(12, 0, 8, 4),
                                          child: Row(
                                            children: [
                                              if (listing['phone'] != null && listing['phone'].toString().isNotEmpty)
                                                Text(
                                                  '\u{1F4DE} ${listing['phone']}',
                                                  style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                                ),
                                              const Spacer(),
                                              Container(
                                                decoration: BoxDecoration(color: const Color(0xFF2563EB).withValues(alpha: 0.12), shape: BoxShape.circle),
                                                child: IconButton(
                                                  icon: const Icon(Icons.refresh, color: Color(0xFF2563EB), size: 20),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                                  tooltip: tr('renew'),
                                                  onPressed: () => renewListing(id),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Container(
                                                decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.12), shape: BoxShape.circle),
                                                child: IconButton(
                                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                                  tooltip: tr('remove'),
                                                  onPressed: () => deleteListing(id),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }
}

class _StatusTab extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  const _StatusTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFF2563EB);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? c : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? c : Colors.grey.shade300),
        ),
        child: Text(
          '$label ($count)',
          style: TextStyle(
            color: selected ? Colors.white : Colors.grey[700],
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
