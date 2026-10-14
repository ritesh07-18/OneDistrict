import 'dart:async';
import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/services/auto_notification_service.dart';

/// Combined notification center. The admin can send an immediate (manual)
/// push to all users, manage the reusable broadcast pool, fire a test
/// notification on the device in hand, and review push logs — all from a
/// single screen.
class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final titleController = TextEditingController();
  final bodyController = TextEditingController();

  List<Map<String, dynamic>> _pool = [];
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;
  bool _sendingManual = false;
  bool _sendingPool = false;
  bool _sendingTest = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  bool _firstLoad = true;

  Future<void> _loadData() async {
    if (_firstLoad) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final pool = await Supabase.instance.client
          .from('notification_pool')
          .select()
          .order('created_at', ascending: false);
      _pool = List<Map<String, dynamic>>.from(pool);
    } catch (e) {
      _loadError = userErrorMessage(e);
    }
    try {
      final logs = await Supabase.instance.client
          .from('auto_push_log')
          .select()
          .order('sent_at', ascending: false)
          .limit(20);
      _logs = List<Map<String, dynamic>>.from(logs);
    } catch (_) {}
    _firstLoad = false;
    if (mounted) setState(() => _loading = false);
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), backgroundColor: Colors.red, content: Text(msg)),
    );
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), backgroundColor: Colors.green, content: Text(msg)),
    );
  }

  Future<void> _sendManual() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final title = titleController.text.trim();
    if (title.isEmpty) {
      _showError(tr('notif_title_required'));
      return;
    }
    final body = bodyController.text.trim();

    setState(() => _sendingManual = true);
    try {
      await Supabase.instance.client.from('notifications').insert({
        'title': title,
        'body': body,
        'sent_by': Supabase.instance.client.auth.currentUser!.id,
      });

      try {
        await Supabase.instance.client.functions.invoke(
          'send-notification',
          body: {'title': title, 'body': body},
        );
      } catch (e) {
        debugPrint('FCM push failed: $e');
      }

      titleController.clear();
      bodyController.clear();
      _showSuccess(tr('notification_sent'));
    } catch (e) {
      _showError(userErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sendingManual = false);
    }
  }

  Future<void> _addMessage() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('add_notif_message')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: tr('notif_title'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              decoration: InputDecoration(
                labelText: tr('notif_body'),
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('save')),
          ),
        ],
      ),
    );

    if (result == true) {
      if (titleCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) {
        _showError(tr('fill_both_fields'));
        return;
      }
      try {
        await Supabase.instance.client.from('notification_pool').insert({
          'title': titleCtrl.text.trim(),
          'body': bodyCtrl.text.trim(),
          'active': true,
        });
        _showSuccess(tr('message_added'));
        _loadData();
      } catch (e) {
        String errMsg = userErrorMessage(e);
        if (errMsg.contains('relation') || errMsg.contains('does not exist')) {
          _showError(tr('table_not_found'));
        } else if (errMsg.contains('row-level security')) {
          _showError(tr('rls_blocked'));
        } else {
          _showError(errMsg);
        }
      }
    }
  }

  Future<void> _editMessage(Map<String, dynamic> msg) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final titleCtrl = TextEditingController(text: msg['title'] ?? '');
    final bodyCtrl = TextEditingController(text: msg['body'] ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('edit_notif_message')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: tr('notif_title'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              decoration: InputDecoration(
                labelText: tr('notif_body'),
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('save')),
          ),
        ],
      ),
    );

    if (result == true) {
      if (titleCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) {
        _showError(tr('fill_both_fields'));
        return;
      }
      try {
        await Supabase.instance.client.from('notification_pool').update({
          'title': titleCtrl.text.trim(),
          'body': bodyCtrl.text.trim(),
        }).eq('id', msg['id']);
        _showSuccess(tr('message_updated'));
        _loadData();
      } catch (e) {
        _showError(userErrorMessage(e));
      }
    }
  }

  Future<void> _toggleActive(int id, bool current) async {
    final newValue = !current;
    setState(() {
      final idx = _pool.indexWhere((m) => m['id'] == id);
      if (idx != -1) _pool[idx] = {..._pool[idx], 'active': newValue};
    });
    try {
      await Supabase.instance.client
          .from('notification_pool')
          .update({'active': newValue}).eq('id', id);
    } catch (e) {
      setState(() {
        final idx = _pool.indexWhere((m) => m['id'] == id);
        if (idx != -1) _pool[idx] = {..._pool[idx], 'active': current};
      });
      _showError(userErrorMessage(e));
    }
  }

  Future<void> _deleteMessage(int id) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('delete')),
        content: Text(tr('delete_notif_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: Text(tr('delete')),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await Supabase.instance.client
            .from('notification_pool')
            .delete()
            .eq('id', id);
        _loadData();
      } catch (e) {
        _showError(userErrorMessage(e));
      }
    }
  }

  /// Fires one notification on this device right now, using the same
  /// personalised Hinglish copy the hourly schedule uses. Proves the channel,
  /// the permission and the copy all work without waiting for the next slot.
  Future<void> _sendTestNow() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    setState(() => _sendingTest = true);
    try {
      final ok = await AutoNotificationService.showNow();
      if (!mounted) return;
      if (ok) {
        _showSuccess(tr('test_notification_sent'));
      } else {
        _showError(tr('test_notification_failed'));
      }
    } catch (e) {
      if (mounted) _showError(userErrorMessage(e));
    }
    if (mounted) setState(() => _sendingTest = false);
  }

  Future<void> _sendPoolNow() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    setState(() => _sendingPool = true);
    try {
      if (_pool.isEmpty) {
        _showError(tr('no_messages'));
        if (mounted) setState(() => _sendingPool = false);
        return;
      }
      final activeMessages = _pool.where((m) => m['active'] == true).toList();
      if (activeMessages.isEmpty) {
        _showError(tr('no_active_messages'));
        if (mounted) setState(() => _sendingPool = false);
        return;
      }
      final msg =
          activeMessages[DateTime.now().millisecond % activeMessages.length];

      final response = await Supabase.instance.client.functions.invoke(
        'send-notification',
        body: {
          'title': msg['title'],
          'body': msg['body'],
        },
      ).timeout(const Duration(seconds: 60));
      if (!mounted) return;
      final data = response.data;
      if (response.status == 200) {
        final total = data is Map ? (data['total'] ?? 0) : 0;
        _showSuccess('${tr('push_sent')}: $total ${tr('devices')}, "${msg['title']}"');
        try {
          await Supabase.instance.client.from('auto_push_log').insert({
            'pool_message_id': msg['id'],
            'title': msg['title'],
            'body': msg['body'],
            'sent_count': total,
            'failed_count': 0,
          });
        } catch (_) {}
        _loadData();
      } else {
        final errMsg = data is Map ? (data['error'] ?? 'Unknown error') : 'Failed';
        _showError(errMsg);
      }
    } on TimeoutException {
      if (mounted) _showError(tr('function_timeout'));
    } catch (e) {
      if (!mounted) return;
      String msg = userErrorMessage(e);
      if (msg.contains('not found') ||
          msg.contains('404') ||
          msg.contains('FunctionsException')) {
        _showError(tr('function_not_deployed'));
      } else {
        _showError(msg);
      }
    }
    if (mounted) setState(() => _sendingPool = false);
  }

  @override
  void dispose() {
    titleController.dispose();
    bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final theme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('send_notification')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: tr('add_notif_message'),
            onPressed: _addMessage,
          ),
        ],
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_loadError != null && _pool.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  color: Colors.orange.shade700),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tr('run_setup_sql'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr('run_setup_sql_desc'),
                            style: TextStyle(
                                fontSize: 13, color: Colors.orange.shade700),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            'supabase/migrations/004_auto_push_setup.sql',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange.shade900,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Manual push section
                  Text(
                    tr('push_notifications'),
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('push_notifications_sub'),
                    style: TextStyle(
                        fontSize: 12, color: theme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      labelText: tr('notif_title'),
                      border: const OutlineInputBorder(),
                    ),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                    const SizedBox(height: 12),
                  TextField(
                    controller: bodyController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: tr('notif_body'),
                      border: const OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _sendingManual ? null : _sendManual,
                      icon: _sendingManual
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: OneDistrictThreeDotLoader(
                                dotSize: 6,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                      label: Text(
                          _sendingManual ? tr('sending') : tr('send_to_all')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('notif_helper'),
                    style:
                        const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Scheduled / auto-push section
                  Row(
                    children: [
                      Icon(Icons.schedule_send, size: 20, color: theme.primary),
                      const SizedBox(width: 8),
                      Text(
                        tr('scheduled_notifications'),
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: theme.onSurface),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('scheduled_notifications_sub'),
                    style:
                        TextStyle(fontSize: 12, color: theme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),

                  // Send now card
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: theme.primaryContainer.withValues(alpha: 0.3),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: theme.primary,
                          child: const Icon(Icons.send,
                              color: Colors.white, size: 20),
                        ),
                        title: Text(
                          tr('send_now'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          tr('send_now_sub'),
                          style: TextStyle(
                              color: theme.onSurfaceVariant, fontSize: 12),
                        ),
                        trailing: _sendingPool
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: OneDistrictThreeDotLoader(
                                    dotSize: 6),
                              )
                            : Icon(Icons.play_circle_fill,
                                color: theme.primary, size: 28),
                        onTap: _sendingPool ? null : _sendPoolNow,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Test on this device card — same copy the hourly schedule
                  // sends, fired immediately on this phone only.
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: theme.primaryContainer.withValues(alpha: 0.3),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: theme.primary,
                          child: const Icon(Icons.notifications_active,
                              color: Colors.white, size: 20),
                        ),
                        title: Text(
                          tr('test_notification_now'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          tr('test_notification_now_sub'),
                          style: TextStyle(
                              color: theme.onSurfaceVariant, fontSize: 12),
                        ),
                        trailing: _sendingTest
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: OneDistrictThreeDotLoader(
                                    dotSize: 6),
                              )
                            : Icon(Icons.bolt,
                                color: theme.primary, size: 28),
                        onTap: _sendingTest ? null : _sendTestNow,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Pool header
                  Row(
                    children: [
                      Icon(Icons.message, size: 20, color: theme.primary),
                      const SizedBox(width: 8),
                      Text(
                        tr('message_pool'),
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: theme.onSurface),
                      ),
                      const Spacer(),
                      Text(
                        '${_pool.length}',
                        style: TextStyle(
                            fontSize: 14, color: theme.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_pool.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(Icons.inbox_outlined,
                                size: 48,
                                color: theme.onSurfaceVariant
                                    .withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            Text(
                              tr('no_messages'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._pool.map((msg) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(msg['title'] ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(msg['body'] ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                            ),
                            leading: Icon(
                              msg['active'] == true
                                  ? Icons.notifications_active
                                  : Icons.notifications_off,
                              color: msg['active'] == true
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined,
                                      color: Colors.blue, size: 20),
                                  tooltip: tr('edit'),
                                  onPressed: () => _editMessage(msg),
                                ),
                                Switch(
                                  value: msg['active'] == true,
                                  onChanged: (v) =>
                                      _toggleActive(msg['id'], msg['active']),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red, size: 20),
                                  onPressed: () => _deleteMessage(msg['id']),
                                ),
                              ],
                            ),
                          ),
                        )),

                  const SizedBox(height: 24),

                  // Logs header
                  Row(
                    children: [
                      Icon(Icons.history, size: 20, color: theme.primary),
                      const SizedBox(width: 8),
                      Text(
                        tr('recent_push_logs'),
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: theme.onSurface),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_logs.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(Icons.inbox_outlined,
                                size: 48,
                                color: theme.onSurfaceVariant
                                    .withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            Text(
                              tr('no_push_logs'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._logs.map((log) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.check_circle,
                                color: Colors.green, size: 20),
                            title: Text(log['title'] ?? '',
                                style: const TextStyle(fontSize: 14)),
                            subtitle: Text(
                              '${log['sent_count'] ?? 0} ${tr('sent')} · ${log['failed_count'] ?? 0} ${tr('failed')}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text(
                              _formatDate(log['sent_at']),
                              style: TextStyle(
                                  fontSize: 11,
                                  color: theme.onSurfaceVariant),
                            ),
                          ),
                        )),
                ],
              ),
            ),
    );
  }

  String _formatDate(String? iso) {
    if (iso == null) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day}/${dt.month} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}
