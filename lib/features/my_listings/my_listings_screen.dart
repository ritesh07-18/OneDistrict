import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../listings/edit_listings_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/utils/image_utils.dart';
import '../../core/widgets/image_placeholder.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  List<dynamic> listings = [];
  bool loading = true;
  bool error = false;
  int? _renewingId;
  bool _expiryNotified = false;

  String tr(String key) => Provider.of<LanguageProvider>(context).tr(key);

  String trWith(String key, Map<String, String> values) =>
      Provider.of<LanguageProvider>(context).trWith(key, values);

  String trCategory(String name) => Provider.of<LanguageProvider>(context).trCategory(name);

  @override
  void initState() {
    super.initState();
    loadListings();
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
    return DateTime.parse(exp.toString()).toLocal().difference(DateTime.now()).inDays;
  }

  void _checkExpiringSoon() {
    if (_expiryNotified) return;
    final now = DateTime.now();
    final expiring = listings.where((l) {
      if (l['status'] != 'approved' || l['expires_at'] == null) return false;
      final days = DateTime.parse(l['expires_at'].toString()).toLocal().difference(now).inDays;
      return days >= 0 && days <= 3;
    }).toList();
    if (expiring.isEmpty) return;
    _expiryNotified = true;
    final listing = expiring.first;
    final days = DateTime.parse(listing['expires_at'].toString()).toLocal().difference(now).inDays;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(trWith('expires_in', {
            'title': listing['title'] ?? '',
            'days': '$days',
          })),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(label: tr('renew'), onPressed: () => renewListing(listing)),
        ),
      );
    });
  }

  Future<void> renewListing(dynamic listing) async {
    setState(() => _renewingId = listing['id']);
    try {
      final result = await Supabase.instance.client.rpc('renew_listing', params: {
        'listing_id': listing['id'],
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result == true
              ? tr('renewed_30')
              : tr('could_not_renew'))),
        );
      }
      if (result == true) loadListings(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _renewingId = null);
    }
  }

  Widget _expiryInfo(dynamic listing) {
    if (listing['expires_at'] == null) return const SizedBox.shrink();
    final days = daysLeft(listing);
    if (days < 0) {
      return Text(
        tr('expired'),
        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
      );
    }
    final color = days <= 3 ? Colors.orange.shade800 : const Color(0xFF16A34A);
    return Text(
      trWith('days_left', {'days': '$days'}),
      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
    );
  }

  Future<void> deleteListing(int id) async {
    await Supabase.instance.client.from('listings').delete().eq('id', id);
    loadListings(silent: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('listing_deleted'))),
      );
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
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('cancel')),
            ),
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('my_listings')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: listings.isEmpty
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
          : ListView.builder(
              itemCount: listings.length,
              itemBuilder: (context, index) {
                final listing = listings[index];
                return Card(
                  margin: const EdgeInsets.all(10),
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
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) => const ImagePlaceholder(),
                                  errorWidget: (context, _, _) => const Icon(Icons.image),
                                ),
                              )
                            : const Icon(Icons.image),
                        title: Text(
                          listing['title'] ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('${trCategory(listing['type']?.toString() ?? '')} \u2022 ${listing['location']}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: listing['status'] == 'approved'
                                    ? Color(0xFF16A34A).withValues(alpha: 0.12)
                                    : listing['status'] == 'rejected'
                                        ? Colors.red.shade100
                                        : Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(listing['status'] ?? 'pending', style: const TextStyle(fontSize: 12)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () async {
                                final updated = await Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => EditListingScreen(listing: listing)),
                                );
                                if (updated == true) loadListings(silent: true);
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => showDeleteDialog(listing['id']),
                            ),
                          ],
                        ),
                      ),
                      if (listing['status'] == 'approved')
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                          child: Row(
                            children: [
                              Expanded(child: _expiryInfo(listing)),
                              if (_renewingId == listing['id'])
                                const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: Padding(
                                    padding: EdgeInsets.all(4),
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                )
                              else
                                IconButton(
                                  icon: const Icon(Icons.refresh, color: Color(0xFF2563EB), size: 22),
                                  tooltip: tr('renew'),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                                  onPressed: () => renewListing(listing),
                                ),
                            ],
                          ),
                        ),
                      if (listing['status'] == 'rejected' &&
                          listing['rejection_reason'] != null &&
                          listing['rejection_reason'].toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Text(
                            trWith('reason', {'reason': listing['rejection_reason']?.toString() ?? ''}),
                            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
