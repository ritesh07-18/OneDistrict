import 'package:flutter/material.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';

/// TEMPORARY admin testing aid: wipes grocery order history so test payments
/// don't clutter customer / store / admin history.
///
/// Gated by `kGroceryTestToolsEnabled` and removable — see `test_tools.dart`.
class AdminTestToolsCard extends StatefulWidget {
  final Future<void> Function()? onCleared;
  const AdminTestToolsCard({super.key, this.onCleared});

  @override
  State<AdminTestToolsCard> createState() => _AdminTestToolsCardState();
}

class _AdminTestToolsCardState extends State<AdminTestToolsCard> {
  bool _includePayouts = true;
  bool _busy = false;

  Future<void> _confirmAndClear() async {
    var typed = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Clear grocery order history?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This permanently deletes ALL grocery orders and their items, '
                  'delivery details, status history, settlement entries, promo '
                  'redemptions, support requests and linked notifications. It '
                  'cannot be undone.\n\nFor testing only.',
                ),
                const SizedBox(height: 16),
                const Text('Type CLEAR to confirm:'),
                const SizedBox(height: 8),
                TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'CLEAR',
                  ),
                  onChanged: (v) => setLocal(() => typed = v),
                ),
                if (_includePayouts) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Generated store payouts will also be cleared.',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: typed.trim() == 'CLEAR'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Clear history'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final res = await GroceryService.clearGroceryOrderHistory(
        includePayouts: _includePayouts,
      );
      if (!mounted) return;
      final orders = res['orders'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cleared $orders grocery order(s).')),
      );
      await widget.onCleared?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 20, color: Color(0xFFDC2626)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Testing tools (temporary)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Used while testing payments. Remove this card before going live.',
            style: TextStyle(fontSize: 12, color: Colors.grey[700]),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _includePayouts,
            onChanged: _busy
                ? null
                : (v) => setState(() => _includePayouts = v ?? false),
            title: const Text('Also clear generated store payouts'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: _busy ? null : _confirmAndClear,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_forever_outlined),
            label: const Text('Clear grocery order history'),
          ),
        ],
      ),
    );
  }
}
