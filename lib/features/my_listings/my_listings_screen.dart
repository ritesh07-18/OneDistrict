import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../listings/edit_listings_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/utils/image_utils.dart';
import '../../core/widgets/image_placeholder.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/services/listing_expiry_service.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  List<dynamic> listings = [];
  bool loading = true;
  bool error = false;
  bool _expiryNotified = false;
  int _selectedTab = 0; // 0=All, 1=Active, 2=Expiring, 3=Expired
  final Set<int> _renewLoadingIds = {};

  String tr(String key) => Provider.of<LanguageProvider>(context).tr(key);
  String trWith(String key, Map<String, String> values) =>
      Provider.of<LanguageProvider>(context).trWith(key, values);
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
    // Check expiry reminders when screen opens
    ListingExpiryService.checkAndNotifyExpiryReminders();
  }

  Future<void> loadListings({bool silent = false}) async {
    if (!silent) setState(() { loading = true; error = false; });
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() { listings = data; loading = false; });
        _checkExpiringSoon();
      }
    } catch (e) {
      if (mounted) setState(() { loading = false; error = true; });
    }
  }

  int daysLeft(dynamic listing) {
    final exp = listing['expires_at'];
    if (exp == null) return 30;
    return DateTime.parse(exp.toString()).toUtc().difference(DateTime.now().toUtc()).inDays;
  }

  String _expiryStatus(dynamic listing) {
    return ListingExpiryService.getExpiryStatus(listing is Map<String, dynamic> ? listing : Map<String, dynamic>.from(listing));
  }

  void _checkExpiringSoon() {
    if (_expiryNotified) return;
    final now = DateTime.now().toUtc();
    final expiring = listings.where((l) {
      if (l['status'] != 'approved' || l['expires_at'] == null) return false;
      final days = DateTime.parse(l['expires_at'].toString()).toUtc().difference(now).inDays;
      return days >= 0 && days <= 3;
    }).toList();
    if (expiring.isEmpty) return;
    _expiryNotified = true;
    final listing = expiring.first;
    final days = DateTime.parse(listing['expires_at'].toString()).toUtc().difference(now).inDays;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(trWith('expires_in', {
            'title': listing['title'] ?? '',
            'days': '$days',
          })),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: tr('renew'),
            onPressed: () => _renewListing(listing['id']),
          ),
        ),
      );
    });
  }

  Future<void> _renewListing(int id) async {
    setState(() { _renewLoadingIds.add(id); });
    final success = await ListingExpiryService.renewListing(id);
    if (mounted) {
      setState(() { _renewLoadingIds.remove(id); });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(success ? tr('renewed_30') : tr('could_not_renew'))),
      );
      if (success) loadListings(silent: true);
    }
  }

  List<dynamic> get _filteredListings {
    switch (_selectedTab) {
      case 1: // Active
        return listings.where((l) => _expiryStatus(l) == 'active' && l['status'] == 'approved').toList();
      case 2: // Expiring Soon
        return listings.where((l) => _expiryStatus(l) == 'expiring_soon').toList();
      case 3: // Expired
        return listings.where((l) => _expiryStatus(l) == 'expired').toList();
      default: // All
        return listings;
    }
  }

  Widget _expiryBadge(dynamic listing) {
    final status = _expiryStatus(listing);
    final days = daysLeft(listing);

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
        text = days == 0 ? 'Today' : days == 1 ? 'Tomorrow' : '$days days';
        break;
      case 'active':
        bgColor = const Color(0xFF16A34A).withValues(alpha: 0.08);
        textColor = const Color(0xFF16A34A);
        text = '$days days';
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  Future<void> deleteListing(int id) async {
    await Supabase.instance.client.from('listings').delete().eq('id', id);
    loadListings(silent: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('listing_deleted'))));
    }
  }

  Future<void> showDeleteDialog(int id) async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(tr('delete_listing')),
          content: Text(tr('delete_listing_confirm')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('cancel'))),
            ElevatedButton(
              onPressed: () { Navigator.pop(context); deleteListing(id); },
              child: Text(tr('delete')),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(tr('my_listings')),
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
        ),
        body: Center(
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
        ),
      );
    }

    final filtered = _filteredListings;
    final activeCount = listings.where((l) => _expiryStatus(l) == 'active' && l['status'] == 'approved').length;
    final expiringCount = listings.where((l) => _expiryStatus(l) == 'expiring_soon').length;
    final expiredCount = listings.where((l) => _expiryStatus(l) == 'expired').length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('my_listings')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: ResponsiveContent(
          maxWidth: 1200,
          child: listings.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.list_alt, size: 60, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(tr('no_listings_yet'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            )
          : Column(
              children: [
                // Status filter tabs
                Container(
                  height: 44,
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChip(label: tr('all'), count: listings.length, selected: _selectedTab == 0, onTap: () => setState(() => _selectedTab = 0)),
                      const SizedBox(width: 8),
                      _FilterChip(label: tr('active'), count: activeCount, selected: _selectedTab == 1, onTap: () => setState(() => _selectedTab = 1), color: const Color(0xFF16A34A)),
                      const SizedBox(width: 8),
                      _FilterChip(label: tr('expiring_soon'), count: expiringCount, selected: _selectedTab == 2, onTap: () => setState(() => _selectedTab = 2), color: Colors.orange),
                      const SizedBox(width: 8),
                      _FilterChip(label: tr('expired'), count: expiredCount, selected: _selectedTab == 3, onTap: () => setState(() => _selectedTab = 3), color: Colors.red),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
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
                          padding: const EdgeInsets.only(top: 4, bottom: 20),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final listing = filtered[index];
                            final id = listing['id'] is int ? listing['id'] : int.tryParse(listing['id'].toString()) ?? 0;
                            final status = listing['status']?.toString() ?? 'pending';
                            final expiryStatus = _expiryStatus(listing);
                            final isRenewLoading = _renewLoadingIds.contains(id);
                            final isExpired = expiryStatus == 'expired';
                            final isExpiringSoon = expiryStatus == 'expiring_soon';

                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    leading: listing['image_url'] != null && listing['image_url'].toString().isNotEmpty
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(10),
                                            child: CachedNetworkImage(
                                              imageUrl: thumbnailUrl(listing['image_url']),
                                              width: 56,
                                              height: 56,
                                              fit: BoxFit.cover,
                                              placeholder: (_, _) => const ImagePlaceholder(),
                                              errorWidget: (context, _, _) => const Icon(Icons.image),
                                            ),
                                          )
                                        : const SizedBox(width: 56, height: 56, child: Icon(Icons.image, color: Colors.grey)),
                                    title: Text(
                                      listing['title'] ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    subtitle: Text('${trCategory(listing['type']?.toString() ?? '')} \u2022 ${listing['location']}'),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: status == 'approved'
                                                ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                                                : status == 'rejected'
                                                    ? Colors.red.shade100
                                                    : Colors.orange.shade100,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(status, style: const TextStyle(fontSize: 11)),
                                        ),
                                        const SizedBox(width: 2),
                                        IconButton(
                                          icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                          onPressed: () async {
                                            final updated = await Navigator.push(
                                              context,
                                              MaterialPageRoute(builder: (_) => EditListingScreen(listing: listing)),
                                            );
                                            if (updated == true) loadListings(silent: true);
                                          },
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                          onPressed: () => showDeleteDialog(id),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Expiry info + renew button row
                                  if (status == 'approved')
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
                                      child: Row(
                                        children: [
                                          _expiryBadge(listing),
                                          const SizedBox(width: 8),
                                          if (listing['expires_at'] != null)
                                            Text(
                                              trWith('expires_at', {'date': _safeDate(listing['expires_at'].toString())}),
                                              style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                            ),
                                          const Spacer(),
                                          if (isExpired || isExpiringSoon)
                                            isRenewLoading
                                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                                : ElevatedButton.icon(
                                                    onPressed: () => _renewListing(id),
                                                    icon: const Icon(Icons.refresh, size: 14),
                                                    label: Text(tr('renew'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: isExpired ? Colors.red : const Color(0xFF2563EB),
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                      minimumSize: Size.zero,
                                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                    ),
                                                  ),
                                        ],
                                      ),
                                    ),
                                  if (status == 'rejected' &&
                                      listing['rejection_reason'] != null &&
                                      listing['rejection_reason'].toString().isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                      child: Text(
                                        trWith('reason', {'reason': listing['rejection_reason']?.toString() ?? ''}),
                                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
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
          ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? const Color(0xFF2563EB);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? chipColor : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? chipColor : Colors.grey.shade300,
          ),
          boxShadow: selected ? [BoxShadow(blurRadius: 4, color: chipColor.withValues(alpha: 0.3))] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label ($count)',
              style: TextStyle(
                color: selected ? Colors.white : Colors.grey[700],
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
