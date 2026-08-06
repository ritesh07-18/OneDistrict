import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../../../language_provider.dart';
import '../../listings/edit_listings_screen.dart';
import '../../../core/cache/cache_service.dart';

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
  String selectedCategory = 'All';
  final Set<int> _actionLoadingIds = {};

  String Function(String) get tr => Provider.of<LanguageProvider>(context).tr;
  String Function(String, Map<String, String>) get trWith => Provider.of<LanguageProvider>(context).trWith;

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
        if (selectedCategory != 'All' && l['type'] != selectedCategory) return false;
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

  Map<String, int> get categoryCounts {
    final counts = <String, int>{'All': allListings.length};
    for (final l in allListings) {
      final type = l['type']?.toString() ?? 'Other';
      counts[type] = (counts[type] ?? 0) + 1;
    }
    return counts;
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
      final result = await Supabase.instance.client.rpc('renew_listing', params: {
        'listing_id': id,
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
      if (mounted) setState(() { _actionLoadingIds.remove(id); });
    }
  }

  Future<void> deleteListing(int id) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('remove_listing')),
        content: Text(tr('remove_listing_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('listing_removed'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('failed_to_remove'))),
        );
      }
    } finally {
      if (mounted) setState(() { _actionLoadingIds.remove(id); });
    }
  }

  void showRejectDialog(int id) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('reject_listing')),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(hintText: tr('rejection_reason')),
        ),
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

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('listing_management')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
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
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: ['All', 'Property', 'Business', 'Vehicle', 'Service'].map((cat) {
                          final selected = selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('${Provider.of<LanguageProvider>(context).trCategory(cat)} (${categoryCounts[cat] ?? 0})'),
                              selected: selected,
                              onSelected: (_) { selectedCategory = cat; applyFilter(); },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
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
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        title: Text(listing['title'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                                        subtitle: Text('${Provider.of<LanguageProvider>(context).trCategory(listing['type'])} \u2022 ${listing['location']}\n${trWith('status_label', {'status': status})}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isLoading)
                                              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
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
                                      if (status == 'pending' || status == 'rejected')
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            children: [
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                                                  shape: BoxShape.circle,
                                                ),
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
                                                decoration: BoxDecoration(
                                                  color: Colors.red.withValues(alpha: 0.12),
                                                  shape: BoxShape.circle,
                                                ),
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
                                      if (status == 'approved')
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(12, 0, 8, 4),
                                          child: Row(
                                            children: [
                                              if (listing['expires_at'] != null)
                                                Expanded(
                                                  child: Text(
                                                    trWith('expires_at', {'date': listing['expires_at'].toString().substring(0, 10)}),
                                                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                )
                                              else
                                                const Spacer(),
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                                                  shape: BoxShape.circle,
                                                ),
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
                                                decoration: BoxDecoration(
                                                  color: Colors.red.withValues(alpha: 0.12),
                                                  shape: BoxShape.circle,
                                                ),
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
