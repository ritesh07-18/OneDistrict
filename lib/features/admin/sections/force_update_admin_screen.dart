import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../language_provider.dart';

/// Admin screen to configure the force-update settings (stored in the
/// `app_updates` Supabase table) and push an update notification to every
/// registered device via the `send-notification` edge function.
class ForceUpdateAdminScreen extends StatefulWidget {
  const ForceUpdateAdminScreen({super.key});

  @override
  State<ForceUpdateAdminScreen> createState() => _ForceUpdateAdminScreenState();
}

class _ForceUpdateAdminScreenState extends State<ForceUpdateAdminScreen> {
  final latestVersionController = TextEditingController();
  final minVersionController = TextEditingController();
  final updateUrlController = TextEditingController();
  final titleEnController = TextEditingController();
  final titleHiController = TextEditingController();
  final messageEnController = TextEditingController();
  final messageHiController = TextEditingController();

  bool loading = true;
  bool saving = false;
  bool sending = false;
  bool forceUpdate = false;

  @override
  void initState() {
    super.initState();
    loadConfig();
  }

  @override
  void dispose() {
    latestVersionController.dispose();
    minVersionController.dispose();
    updateUrlController.dispose();
    titleEnController.dispose();
    titleHiController.dispose();
    messageEnController.dispose();
    messageHiController.dispose();
    super.dispose();
  }

  Future<void> loadConfig() async {
    setState(() => loading = true);
    try {
      final rows = await Supabase.instance.client
          .from('app_updates')
          .select()
          .order('id', ascending: true)
          .limit(1);
      if (rows.isNotEmpty) {
        final row = (rows.first as Map).cast<String, dynamic>();
        latestVersionController.text = row['latest_version']?.toString() ?? '';
        minVersionController.text = row['min_version']?.toString() ?? '';
        updateUrlController.text = row['update_url']?.toString() ?? '';
        titleEnController.text = row['title_en']?.toString() ?? '';
        titleHiController.text = row['title_hi']?.toString() ?? '';
        messageEnController.text = row['message_en']?.toString() ?? '';
        messageHiController.text = row['message_hi']?.toString() ?? '';
        forceUpdate = row['force_update'] == true;
      }
    } catch (e) {
      if (mounted) {
        final trWith =
            Provider.of<LanguageProvider>(context, listen: false).trWith;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trWith('failed_error', {'error': e.toString()}))),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> saveConfig() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final versionReg = RegExp(r'^\d+\.\d+\.\d+$');
    if (!versionReg.hasMatch(latestVersionController.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('enter_valid_version'))),
      );
      return;
    }
    if (!versionReg.hasMatch(minVersionController.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('enter_valid_version'))),
      );
      return;
    }

    setState(() => saving = true);
    try {
      final rows = await Supabase.instance.client
          .from('app_updates')
          .select('id')
          .limit(1);

      final payload = {
        'latest_version': latestVersionController.text.trim(),
        'min_version': minVersionController.text.trim(),
        'force_update': forceUpdate,
        'update_url': updateUrlController.text.trim(),
        'title_en': titleEnController.text.trim(),
        'title_hi': titleHiController.text.trim(),
        'message_en': messageEnController.text.trim(),
        'message_hi': messageHiController.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (rows.isNotEmpty) {
        await Supabase.instance.client
            .from('app_updates')
            .update(payload)
            .eq('id', rows.first['id']);
      } else {
        await Supabase.instance.client.from('app_updates').insert(payload);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('update_settings_saved'))),
        );
      }
    } catch (e) {
      if (mounted) {
        final trWith =
            Provider.of<LanguageProvider>(context, listen: false).trWith;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trWith('failed_error', {'error': e.toString()}))),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> sendUpdateNotification() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    setState(() => sending = true);
    try {
      final title = titleEnController.text.trim().isNotEmpty
          ? titleEnController.text.trim()
          : tr('update_available');
      final body = messageEnController.text.trim().isNotEmpty
          ? messageEnController.text.trim()
          : tr('update_required_msg');

      await Supabase.instance.client.from('notifications').insert({
        'title': title,
        'body': body,
        'sent_by': Supabase.instance.client.auth.currentUser!.id,
      });

      try {
        await Supabase.instance.client.functions.invoke(
          'send-notification',
          body: {
            'title': title,
            'body': body,
            'data': {'type': 'force_update'},
          },
        );
      } catch (e) {
        debugPrint('FCM update push failed: $e');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('notification_sent'))),
        );
      }
    } catch (e) {
      if (mounted) {
        final trWith =
            Provider.of<LanguageProvider>(context, listen: false).trWith;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trWith('failed_error', {'error': e.toString()}))),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('force_update')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: latestVersionController,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: tr('latest_version'),
                    hintText: '1.0.1',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: minVersionController,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: tr('min_version'),
                    hintText: '1.0.0',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('force_update_flag')),
                  value: forceUpdate,
                  onChanged: (v) => setState(() => forceUpdate = v),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: updateUrlController,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: tr('update_url'),
                    hintText: 'https://play.google.com/store/apps/...',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(),
                Text(
                  tr('notif_title'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleEnController,
                  decoration: const InputDecoration(
                    labelText: 'EN',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleHiController,
                  decoration: const InputDecoration(
                    labelText: 'HI',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageEnController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Message EN',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageHiController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Message HI',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: saving ? null : saveConfig,
                    icon: saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save),
                    label: Text(saving ? tr('loading') : tr('save_update')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: sending ? null : sendUpdateNotification,
                    icon: sending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.notifications_active),
                    label: Text(sending ? tr('sending') : tr('send_update_notification')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  tr('send_update_notif_hint'),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
