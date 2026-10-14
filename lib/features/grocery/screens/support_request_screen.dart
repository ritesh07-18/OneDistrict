import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';

class SupportRequestScreen extends StatefulWidget {
  final GroceryOrder order;
  const SupportRequestScreen({super.key, required this.order});

  @override
  State<SupportRequestScreen> createState() => _SupportRequestScreenState();
}

class _SupportRequestScreenState extends State<SupportRequestScreen> {
  static const _issues = [
    ('order_delayed', 'Order delayed'),
    ('missing_item', 'Missing item'),
    ('wrong_item', 'Wrong item'),
    ('damaged_item', 'Damaged item'),
    ('payment_issue', 'Payment issue'),
    ('delivery_issue', 'Delivery issue'),
    ('cancel_request', 'Request cancellation'),
    ('contact_support', 'Other / General'),
  ];

  String _selected = 'contact_support';
  final _messageCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await GroceryService.raiseSupport(widget.order.id, _selected, _messageCtrl.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Support request sent. Store will contact you.'), behavior: SnackBarBehavior.floating),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)), backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_support')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${tr('od_order')} #${widget.order.id}', style: TextStyle(fontSize: 13, color: Colors.grey[600])),
            const SizedBox(height: 14),
            Text(tr('od_issue_type'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final issue in _issues)
                  ChoiceChip(
                    label: Text(issue.$2, style: const TextStyle(fontSize: 12)),
                    selected: _selected == issue.$1,
                    onSelected: (_) => setState(() => _selected = issue.$1),
                    selectedColor: const Color(0xFF2563EB),
                    labelStyle:
                        TextStyle(color: _selected == issue.$1 ? Colors.white : Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(tr('od_message'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              controller: _messageCtrl,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Describe the problem...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(color: Colors.white))
                    : const Icon(Icons.send),
                label: Text(tr('submit'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}