import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/home/services/banner_service.dart';
import 'package:onedistrict/core/services/image_compression_service.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';

/// Admin control centre for Home Screen banners.
///
/// This screen is the single source of truth for Home Screen banners. Every
/// banner shown there comes from the `banners` table (managed here); there is
/// no hardcoded banner list anywhere.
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
        _showSnack(_tr('failed_load_banners').replaceAll('{error}', userErrorMessage(e)));
      }
    }
  }

  Future<void> pickAndAddBanner() async {
    final max = BannerService.maxBanners;
    if (banners.length >= max) {
      _showSnack(_tr('banner_limit_reached').replaceAll('{count}', '$max'));
      return;
    }

    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (image == null) return;

    final title = await _promptForTitle();
    if (title == null) return;

    final link = await _promptForLink();
    if (link == null) return;

    try {
      final bytes = await image.readAsBytes();
      final compressed = await ImageCompressionService.compressBytes(bytes);
      await BannerService.addBanner(
        compressed,
        title: title.isEmpty ? null : title,
        linkType: link.$1,
        linkUrl: link.$1 == 'url' ? link.$2 : null,
        eventId: link.$1 == 'event' ? link.$3 : null,
      );
      _showSnack(_tr('banner_added'));
      loadBanners(silent: true);
    } catch (e) {
      _showSnack(_tr('failed_upload_banner').replaceAll('{error}', userErrorMessage(e)));
    }
  }

  /// Asks where the banner should navigate to: no link, an external URL or an
  /// in-app event. Returns (linkType, url, eventId) or null when cancelled.
  Future<(String, String, String)?> _promptForLink() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Where should this banner go?'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'none'),
            child: const Row(children: [Icon(Icons.link_off), SizedBox(width: 12), Text('No link (image only)')]),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'url'),
            child: const Row(children: [Icon(Icons.language), SizedBox(width: 12), Text('External URL')]),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'event'),
            child: const Row(children: [Icon(Icons.event), SizedBox(width: 12), Text('Event in this app')]),
          ),
        ],
      ),
    );
    if (choice == null || choice == 'none' || !mounted) return ('none', '', '');

    if (choice == 'event') {
      return _pickEvent();
    }
    return _promptForUrl();
  }

  Future<(String, String, String)?> _pickEvent() async {
    List<Event> events = [];
    try {
      events = await EventService.fetchActiveEvents();
    } catch (_) {}
    if (!mounted) return null;
    if (events.isEmpty) {
      _showSnack('No active events found. Create an event first.');
      return null;
    }
    final picked = await showModalBottomSheet<Event>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text('Open event detail when tapped',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            for (final e in events)
              ListTile(
                leading: const Icon(Icons.event),
                title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(e.venueDisplay, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(ctx, e),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return null;
    return ('event', '', picked.id);
  }

  Future<(String, String, String)?> _promptForUrl() async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('External URL'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(hintText: 'https://…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (url == null) return null;
    return ('url', url, '');
  }

  Future<String?> _promptForTitle() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('banner_add_title')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(hintText: _tr('banner_title_hint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(_tr('add')),
          ),
        ],
      ),
    );
    return result;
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
        if (mounted) {
          _showSnack(_tr('failed_save_order').replaceAll('{error}', userErrorMessage(e)));
        }
        return;
      }
    }
  }

  Future<void> toggleActive(Map<String, dynamic> banner, bool value) async {
    try {
      await BannerService.toggleBannerActive(banner['id'] as int, value);
      _showSnack(_tr(value ? 'banner_activated' : 'banner_deactivated'));
      loadBanners(silent: true);
    } catch (e) {
      loadBanners(silent: true);
      _showSnack(_tr('failed_update_banner').replaceAll('{error}', userErrorMessage(e)));
    }
  }

  Future<void> confirmRemoveBanner(Map<String, dynamic> banner) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('banner_delete_title')),
        content: Text(_tr('banner_delete_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(_tr('delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await BannerService.removeBanner(banner['id'] as int);
      _showSnack(_tr('banner_deleted'));
      loadBanners(silent: true);
    } catch (e) {
      _showSnack(_tr('failed_remove_banner').replaceAll('{error}', userErrorMessage(e)));
    }
  }

  void _showSnack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(message)));
    }
  }

  String _tr(String key) =>
      Provider.of<LanguageProvider>(context, listen: false).tr(key);

  String _trWith(String key, Map<String, String> values) =>
      Provider.of<LanguageProvider>(context, listen: false).trWith(key, values);

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('banner_manager')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: tr('refresh'),
            onPressed: () => loadBanners(),
          ),
          if (banners.length < BannerService.maxBanners)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: pickAndAddBanner,
              tooltip: _trWith('add_banner', {'count': '${banners.length}'}),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => loadBanners(),
        child: loading
            ? OneDistrictShimmerSkeleton.list()
            : banners.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 160),
                      Icon(Icons.image, size: 60, color: scheme.onSurfaceVariant),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(tr('no_banners'),
                            style: const TextStyle(fontSize: 18)),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(tr('tap_add_banners'),
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Container(
                        width: double.infinity,
                        color: scheme.primaryContainer.withValues(alpha: 0.4),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Text(
                          tr('banner_order_hint'),
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ReorderableListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(vertical: 8),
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
                                        imageUrl: '${banner['image_url']}?width=160&height=120',
                                        width: 80,
                                        height: 60,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => Container(
                                          width: 80,
                                          height: 60,
                                          color: scheme.surfaceContainerHighest,
                                          child: Icon(Icons.broken_image, color: scheme.onSurfaceVariant),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            banner['title']?.toString().trim().isNotEmpty == true
                                                ? banner['title']
                                                : _trWith('banner_number', {'n': '${index + 1}'}),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: (banner['active'] ?? true) == true
                                                      ? AppColors.success
                                                      : scheme.outline,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                (banner['active'] ?? true) == true
                                                    ? tr('banner_active_label')
                                                    : tr('banner_inactive_label'),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: (banner['active'] ?? true) == true
                                                      ? AppColors.statusFulfilled(context)
                                                      : scheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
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
                                                value: (banner['active'] ?? true) as bool,
                                                onChanged: (v) => toggleActive(banner, v),
                                              ),
                                            ],
                                          ),
                                          if ((banner['link_type'] ?? 'url') == 'event' &&
                                              (banner['event_id']?.toString().isNotEmpty ?? false))
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2),
                                              child: Row(
                                                children: [
                                                  const Icon(Icons.event, size: 13, color: AppColors.primary),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'Opens event in app',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (banner['link_type'] != 'event' &&
                                              (banner['link_url']?.toString().trim().isNotEmpty ?? false))
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2),
                                              child: Row(
                                                children: [
                                                  Icon(Icons.language, size: 13, color: scheme.onSurfaceVariant),
                                                  const SizedBox(width: 4),
                                                  Expanded(
                                                    child: Text(
                                                      banner['link_url'].toString(),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: scheme.onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.delete, color: AppColors.danger),
                                      tooltip: tr('banner_delete_title'),
                                      onPressed: () => confirmRemoveBanner(banner),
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
      ),
    );
  }
}