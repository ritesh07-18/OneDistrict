import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../../../language_provider.dart';

class NotificationSenderScreen extends StatefulWidget {
  const NotificationSenderScreen({super.key});

  @override
  State<NotificationSenderScreen> createState() => _NotificationSenderScreenState();
}

class _NotificationSenderScreenState extends State<NotificationSenderScreen> {
  final titleController = TextEditingController();
  final bodyController = TextEditingController();
  bool sending = false;

  Future<void> sendNotification() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    if (titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('notif_title_required'))),
      );
      return;
    }

    setState(() => sending = true);
    try {
      await Supabase.instance.client.from('notifications').insert({
        'title': titleController.text.trim(),
        'body': bodyController.text.trim(),
        'sent_by': Supabase.instance.client.auth.currentUser!.id,
      });

      // Fire the FCM push to all registered devices via the edge function.
      // This is best-effort: the in-app notification already went through.
      try {
        await Supabase.instance.client.functions.invoke(
          'send-notification',
          body: {
            'title': titleController.text.trim(),
            'body': bodyController.text.trim(),
          },
        );
      } catch (e) {
        debugPrint('FCM push failed: $e');
      }

      titleController.clear();
      bodyController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('notification_sent'))),
        );
      }
    } catch (e) {
      if (mounted) {
        final trWith = Provider.of<LanguageProvider>(context, listen: false).trWith;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trWith('failed_error', {'error': e.toString()}))),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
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
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('send_notification')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: titleController,
              decoration: InputDecoration(
                labelText: tr('notif_title'),
                border: const OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: bodyController,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: tr('notif_body'),
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: sending ? null : sendNotification,
                icon: sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send),
                label: Text(sending ? tr('sending') : tr('send_to_all')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Divider(),
            Text(
              tr('notif_helper'),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
