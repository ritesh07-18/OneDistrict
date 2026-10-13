import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';

/// Customer screen to upload a shopping list image and track status.
class GroceryListUploadScreen extends StatefulWidget {
  final GroceryStore store;
  const GroceryListUploadScreen({super.key, required this.store});

  @override
  State<GroceryListUploadScreen> createState() => _GroceryListUploadScreenState();
}

class _GroceryListUploadScreenState extends State<GroceryListUploadScreen> {
  final _picker = ImagePicker();
  List<GroceryListRequest> _myLists = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _myLists = await GroceryService.fetchMyListRequests(widget.store.id);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _upload() async {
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

    final picked = await _picker.pickImage(source: src, maxWidth: 2048, imageQuality: 85);
    if (picked == null) return;

    final noteCtrl = TextEditingController();
    if (!mounted) {
      noteCtrl.dispose();
      return;
    }
    final note = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('od_list_note')),
        content: TextField(
          controller: noteCtrl,
          decoration: InputDecoration(hintText: tr('od_list_note_hint')),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, noteCtrl.text), child: const Text('OK')),
        ],
      ),
    );
    noteCtrl.dispose();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Uploading...'), duration: Duration(minutes: 1)),
    );

    try {
      final bytes = await picked.readAsBytes();
      final compressed = await FlutterImageCompress.compressWithList(
        bytes,
        quality: 50,
        format: CompressFormat.jpeg,
      );
      final fileBytes = compressed.isEmpty ? bytes : compressed;
      final ext = 'jpg';
      final userId = Supabase.instance.client.auth.currentUser?.id ?? 'anon';
      final path = 'grocery-lists/${userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Supabase.instance.client.storage.from('grocery-lists').uploadBinary(path, fileBytes,
          fileOptions: const FileOptions(upsert: true, cacheControl: '31536000'));

      final publicUrl = Supabase.instance.client.storage.from('grocery-lists').getPublicUrl(path);

      await GroceryService.submitListRequest(
        storeId: widget.store.id,
        imageUrl: publicUrl,
        note: note ?? '',
        customerName: Supabase.instance.client.auth.currentUser?.phone ?? '',
        customerPhone: Supabase.instance.client.auth.currentUser?.phone ?? '',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('od_list_submitted_ok'))));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(userErrorMessage(e))));
    }
  }

  void _showHelp() {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('od_shopping_list')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('od_list_help_what'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              Text(tr('od_list_help_step1'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              Text(tr('od_list_help_step2'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              Text(tr('od_list_help_step3'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              Text(tr('od_list_help_step4'), style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('od_list_help_got_it')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('od_list_requests')),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: tr('od_list_help_got_it'),
            onPressed: _showHelp,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _upload,
        icon: const Icon(Icons.add_a_photo),
        label: Text(tr('od_submit_list')),
      ),
      body: _loading
          ? const OneDistrictBagLoaderScreen()
          : _myLists.isEmpty
              ? Center(child: Text(tr('od_list_empty'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _myLists.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _ListCard(req: _myLists[i]),
                  ),
                ),
    );
  }
}

class _ListCard extends StatelessWidget {
  final GroceryListRequest req;
  const _ListCard({required this.req});

  Color _statusColor(String s, BuildContext context) {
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
    final feedbackColor = AppColors.statusReviewed(context);
    final scheme = Theme.of(context).colorScheme;
    String statusLabel(String s) {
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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (req.imageUrl.isNotEmpty)
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => _FullImageScreen(url: req.imageUrl)),
              ),
              child: CachedNetworkImage(imageUrl: req.imageUrl, height: 180, width: double.infinity, fit: BoxFit.cover, errorWidget: (_, _, _) => Container(color: Colors.grey.shade200)),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.statusTint(context, _statusColor(req.status, context)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statusLabel(req.status),
                        style: TextStyle(fontSize: 12, color: _statusColor(req.status, context), fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      DateFormat('dd MMM, hh:mm a').format(req.createdAt),
                      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                if (req.note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(req.note, style: TextStyle(fontSize: 13, color: scheme.onSurface)),
                ],
                if (req.feedback.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.statusTint(context, feedbackColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('od_list_feedback'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: feedbackColor)),
                        const SizedBox(height: 4),
                        Text(req.feedback, style: TextStyle(fontSize: 13, color: scheme.onSurface)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FullImageScreen extends StatelessWidget {
  final String url;
  const _FullImageScreen({required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: InteractiveViewer(
        child: Center(child: CachedNetworkImage(imageUrl: url)),
      ),
    );
  }
}
