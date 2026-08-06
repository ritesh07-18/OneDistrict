import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../language_provider.dart';
import '../../core/services/update_service.dart';

/// Dismissable dialog shown when a newer version is available but not forced.
/// The user can update now or continue using the current version.
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) async {
  final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
  final isHindi = Provider.of<LanguageProvider>(context, listen: false).isHindi;
  final title = isHindi ? info.titleHi : info.titleEn;
  final message = isHindi ? info.messageHi : info.messageEn;

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.system_update_alt, color: Color(0xFF2563EB)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title.isEmpty ? tr('update_available') : title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.isNotEmpty) ...[
            Text(message, style: const TextStyle(height: 1.4)),
            const SizedBox(height: 12),
          ],
          Text(
            '${tr('your_version')} ${info.installedVersion}  \u2192  ${tr('new_version')} ${info.latestVersion}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(tr('later')),
        ),
        FilledButton.icon(
          onPressed: () async {
            Navigator.of(dialogContext).pop();
            final url = info.updateUrl.trim();
            if (url.isEmpty || !UpdateService.isSafeStoreUrl(url)) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('no_update_link'))),
              );
              return;
            }
            await launchUrl(Uri.parse(url),
                mode: LaunchMode.externalApplication);
          },
          icon: const Icon(Icons.system_update_alt),
          label: Text(tr('update_now')),
        ),
      ],
    ),
  );
}
