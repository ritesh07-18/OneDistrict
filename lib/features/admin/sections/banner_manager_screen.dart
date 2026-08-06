import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../../../language_provider.dart';
import '../../../core/services/banner_service.dart';

class BannerManagerScreen extends StatefulWidget {
  const BannerManagerScreen({super.key});

  @override
  State<BannerManagerScreen> createState() => _BannerManagerScreenState();
}

class _BannerManagerScreenState extends State<BannerManagerScreen> {
  List<Map<String, dynamic>> banners = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadBanners();
  }

  Future<void> loadBanners({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      final data = await BannerService.getAllBanners();
      if (mounted) {
        setState(() {
          banners = data;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
        _showSnack(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_load_banners', {'error': e.toString()}));
      }
    }
  }

  Future<void> pickAndAddBanner() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    if (banners.length >= 6) {
      _showSnack(tr('max_banners'));
      return;
    }

    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (image == null) return;

    try {
      await BannerService.addBanner(File(image.path));
      _showSnack(tr('banner_added'));
      loadBanners(silent: true);
    } catch (e) {
      _showSnack(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_upload_banner', {'error': e.toString()}));
    }
  }

  Future<void> moveBanner(int fromIndex, int toIndex) async {
    if (toIndex < 0 || toIndex >= banners.length || fromIndex == toIndex) return;
    setState(() {
      final item = banners.removeAt(fromIndex);
      banners.insert(toIndex, item);
    });
    await persistOrder();
  }

  Future<void> persistOrder() async {
    for (int i = 0; i < banners.length; i++) {
      try {
        await BannerService.updateBannerOrder(banners[i]['id'], i + 1);
      } catch (e) {
        if (mounted) _showSnack(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_save_order', {'error': e.toString()}));
        return;
      }
    }
  }

  Future<void> removeBanner(int id) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    try {
      await BannerService.removeBanner(id);
      _showSnack(tr('banner_removed'));
      loadBanners(silent: true);
    } catch (e) {
      _showSnack(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_remove_banner', {'error': e.toString()}));
    }
  }

  void _showSnack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('banner_manager')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          if (banners.length < 6)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: pickAndAddBanner,
              tooltip: trWith('add_banner', {'count': '${banners.length}'}),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : banners.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.image, size: 60, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(tr('no_banners'), style: const TextStyle(fontSize: 18)),
                      const SizedBox(height: 8),
                      Text(tr('tap_add_banners')),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: const Color(0xFFFFF3E0),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Text(
                        tr('banner_order_hint'),
                        style: const TextStyle(fontSize: 13, color: Color(0xFF7A4A00)),
                      ),
                    ),
                    Expanded(
                      child: ReorderableListView.builder(
                        itemCount: banners.length,
                        onReorderItem: (oldIndex, newIndex) async {
                          setState(() {
                            final item = banners.removeAt(oldIndex);
                            banners.insert(newIndex, item);
                          });
                          await persistOrder();
                        },
                        itemBuilder: (context, index) {
                          final banner = banners[index];
                          return Card(
                            key: ValueKey(banner['id']),
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: CachedNetworkImage(
                                      imageUrl: '${banner['image_url']}?width=120&height=80',
                                      width: 80,
                                      height: 60,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) => Container(
                                        width: 80,
                                        height: 60,
                                        color: Colors.grey[200],
                                        child: const Icon(Icons.broken_image, color: Colors.grey),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          banner['title']?.toString().isNotEmpty == true
                                              ? banner['title']
                                              : trWith('banner_number', {'n': '${index + 1}'}),
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        Text(trWith('order_no', {'index': '${index + 1}'})),
                                        Row(
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.arrow_upward, size: 20),
                                              tooltip: tr('move_up'),
                                              visualDensity: VisualDensity.compact,
                                              onPressed: index == 0 ? null : () => moveBanner(index, index - 1),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.arrow_downward, size: 20),
                                              tooltip: tr('move_down'),
                                              visualDensity: VisualDensity.compact,
                                              onPressed: index == banners.length - 1
                                                  ? null
                                                  : () => moveBanner(index, index + 1),
                                            ),
                                            const SizedBox(width: 8),
                                            Switch(
                                              value: banner['active'] ?? true,
                                              onChanged: (v) async {
                                                try {
                                                  await BannerService.toggleBannerActive(banner['id'], v);
                                                  loadBanners(silent: true);
                                                } catch (e) {
                                                  _showSnack(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_update_banner', {'error': e.toString()}));
                                                }
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => removeBanner(banner['id']),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }

  String Function(String, Map<String, String>) get trWith => Provider.of<LanguageProvider>(context).trWith;
}
