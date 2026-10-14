import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';

/// Shared detail view for a shopping list request (used by the store-owner
/// screen and the admin all-stores screen). Lets staff update status/feedback
/// and lets admins delete the request.
class GroceryShoppingListDetailScreen extends StatefulWidget {
  final GroceryListRequest req;
  const GroceryShoppingListDetailScreen({super.key, required this.req});

  @override
  State<GroceryShoppingListDetailScreen> createState() => _GroceryShoppingListDetailScreenState();
}

class _GroceryShoppingListDetailScreenState extends State<GroceryShoppingListDetailScreen> {
  late String _status;
  late TextEditingController _feedbackCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.req.status;
    _feedbackCtrl = TextEditingController(text: widget.req.feedback);
  }

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await GroceryService.updateListRequestFeedback(
        widget.req.id,
        status: _status,
        feedback: _feedbackCtrl.text.trim(),
      );
      if (mounted) {
        final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('od_list_status_updated'))));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e))));
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _delete() async {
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
      await GroceryService.deleteListRequest(widget.req.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      messenger.showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('od_list_deleted'))));
    } catch (e) {
      debugPrint('Delete shopping list failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(tr('od_list_delete_failed'))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final r = widget.req;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('od_list_image')),
        actions: GroceryService.isAdmin
            ? [
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                  tooltip: tr('od_list_delete_title'),
                  onPressed: _delete,
                ),
              ]
            : null,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (r.imageUrl.isNotEmpty)
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(
                        backgroundColor: Colors.black,
                        iconTheme: const IconThemeData(color: Colors.white),
                      ),
                      body: InteractiveViewer(child: Center(child: CachedNetworkImage(imageUrl: r.imageUrl))),
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CachedNetworkImage(imageUrl: r.imageUrl, width: double.infinity, fit: BoxFit.contain),
                ),
              ),
            const SizedBox(height: 16),
            if (r.storeName.isNotEmpty) ...[
              _infoRow(tr('od_store_name'), r.storeName),
              const SizedBox(height: 8),
            ],
            _infoRow(tr('od_list_customer'), r.customerName.isNotEmpty ? r.customerName : r.customerPhone),
            const SizedBox(height: 8),
            if (r.customerPhone.isNotEmpty) ...[
              _infoRow(tr('od_list_phone'), r.customerPhone),
              const SizedBox(height: 8),
            ],
            if (r.userId != null) ...[
              _infoRow(tr('od_list_user_id'), r.userId!),
              const SizedBox(height: 8),
            ],
            _infoRow('${tr('od_list_id')} #${r.id}', ''),
            const SizedBox(height: 8),
            _infoRow(tr('od_list_time'), DateFormat('dd MMM yyyy, hh:mm a').format(r.createdAt)),
            if (r.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              _infoRow(tr('od_list_note'), r.note),
            ],
            const SizedBox(height: 20),
            Text(tr('od_list_select_status'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'pending', label: Text(tr('od_list_pending'))),
                ButtonSegment(value: 'reviewed', label: Text(tr('od_list_reviewed'))),
                ButtonSegment(value: 'fulfilled', label: Text(tr('od_list_fulfilled'))),
                ButtonSegment(value: 'cancelled', label: Text(tr('od_list_cancelled'))),
              ],
              selected: {_status},
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _feedbackCtrl,
              decoration: InputDecoration(
                labelText: tr('od_list_feedback'),
                hintText: tr('od_list_feedback_hint'),
                border: const OutlineInputBorder(),
              ),
              maxLines: 4,
              textInputAction: TextInputAction.newline,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: OneDistrictThreeDotLoader(color: Colors.white))
                    : Text(tr('od_list_update_status')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}