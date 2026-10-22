import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/core/services/web_notification.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Row that shows the desktop-notification state and lets the user switch
/// browser notifications on — or explains how to un-block them when the
/// browser has already denied them.
///
/// On mobile the row is informational: order updates arrive as phone push
/// notifications instead.
class NotificationSettingsTile extends StatefulWidget {
  const NotificationSettingsTile({super.key, this.dense = true});

  final bool dense;

  /// Shows the tile inside a bottom sheet (used by the store-owner home).
  static Future<void> showSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const NotificationSettingsTile(dense: false),
    );
  }

  @override
  State<NotificationSettingsTile> createState() =>
      _NotificationSettingsTileState();
}

class _NotificationSettingsTileState extends State<NotificationSettingsTile> {
  /// 'granted' | 'default' | 'denied' | 'unsupported' | 'mobile'.
  static String _currentState() {
    if (!kIsWeb) return 'mobile';
    if (!WebNotification.isSupported) return 'unsupported';
    return WebNotification.permission;
  }

  String get _state => _currentState();

  String _statusText(String Function(String) tr) {
    switch (_state) {
      case 'granted':
        return tr('od_notif_on');
      case 'denied':
        return tr('od_notif_blocked');
      case 'unsupported':
        return tr('od_notif_unsupported');
      case 'mobile':
        return tr('od_notif_mobile');
      default:
        return tr('od_notif_off');
    }
  }

  IconData _statusIcon() {
    switch (_state) {
      case 'granted':
        return Icons.notifications_active_outlined;
      case 'denied':
        return Icons.notifications_off_outlined;
      case 'unsupported':
        return Icons.notifications_off_outlined;
      case 'mobile':
        return Icons.smartphone_outlined;
      default:
        return Icons.notifications_none_outlined;
    }
  }

  Color _statusColor() {
    switch (_state) {
      case 'granted':
        return const Color(0xFF16A34A);
      case 'denied':
        return Colors.red;
      default:
        return const Color(0xFF2563EB);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    return ListTile(
      dense: widget.dense,
      leading: Icon(_statusIcon(), color: _statusColor()),
      title: Text(
        tr('od_notifications'),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        _statusText(tr),
        style: const TextStyle(fontSize: 12, color: Colors.grey),
      ),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
      onTap: _handleTap,
    );
  }

  Future<void> _handleTap() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    switch (_state) {
      case 'granted':
        _toast(tr('od_web_notif_enabled_title'), tr('od_web_notif_enabled_body'));
        return;
      case 'denied':
        await _showBlockedDialog(tr);
        return;
      case 'unsupported':
        _toast(tr('od_notif_unsupported'), '');
        return;
      case 'mobile':
        _toast(tr('od_notif_mobile'), '');
        return;
      default:
        final result = await WebNotification.requestPermission();
        if (!mounted) return;
        setState(() {});
        if (result == 'granted') {
          _toast(tr('od_web_notif_enabled_title'), tr('od_web_notif_enabled_body'));
        } else {
          await _showBlockedDialog(tr);
        }
    }
  }

  Future<void> _showBlockedDialog(String Function(String) tr) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('od_notif_blocked_title')),
        content: Text(tr('od_notif_blocked_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(tr('od_notif_ok')),
          ),
        ],
      ),
    );
  }

  void _toast(String title, String body) {
    HoverToast.show(
      context,
      title: title,
      body: body.isEmpty ? null : body,
      icon: Icons.notifications_active_outlined,
      duration: const Duration(seconds: 5),
    );
  }
}
