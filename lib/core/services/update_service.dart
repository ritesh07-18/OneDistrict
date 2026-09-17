import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Result of a version check against the remote `app_updates` config.
enum UpdateStatus { none, force }

class UpdateInfo {
  const UpdateInfo({
    required this.installedVersion,
    required this.latestVersion,
    required this.minVersion,
    required this.forceUpdate,
    required this.updateUrl,
    required this.titleEn,
    required this.titleHi,
    required this.messageEn,
    required this.messageHi,
  });

  const UpdateInfo.defaults()
      : installedVersion = '1.0.0',
        latestVersion = '1.0.0',
        minVersion = '1.0.0',
        forceUpdate = false,
        updateUrl = '',
        titleEn = 'New update available',
        titleHi = '\u0928\u092F\u093E \u0905\u092A\u0921\u0947\u091F \u0909\u092A\u0932\u092C\u094D\u0927 \u0939\u0948',
        messageEn = '',
        messageHi = '';

  factory UpdateInfo.fromMap(Map<String, dynamic> map, String installed) =>
      UpdateInfo(
        installedVersion: installed,
        latestVersion: map['latest_version']?.toString() ?? '1.0.0',
        minVersion: map['min_version']?.toString() ?? '1.0.0',
        forceUpdate: map['force_update'] == true,
        updateUrl: map['update_url']?.toString() ?? '',
        titleEn: map['title_en']?.toString() ?? 'New update available',
        titleHi:
            map['title_hi']?.toString() ?? '\u0928\u092F\u093E \u0905\u092A\u0921\u0947\u091F \u0909\u092A\u0932\u092C\u094D\u0927 \u0939\u0948',
        messageEn: map['message_en']?.toString() ?? '',
        messageHi: map['message_hi']?.toString() ?? '',
      );

  final String installedVersion;
  final String latestVersion;
  final String minVersion;
  final bool forceUpdate;
  final String updateUrl;
  final String titleEn;
  final String titleHi;
  final String messageEn;
  final String messageHi;
}

class UpdateResult {
  const UpdateResult(this.status, this.info);

  final UpdateStatus status;
  final UpdateInfo info;
}

class UpdateService {
  /// Compares the installed app version against the `app_updates` config row
  /// stored in Supabase. The update is forced whenever the installed version is
  /// older than what the admin demands:
  ///   * installed <  min_version                     -> forced update
  ///   * installed <  latest_version  AND force_update -> forced update
  ///   * installed >= latest_version                  -> no update
  /// Any network / table error is swallowed so the app never blocks on a
  /// broken update check.
  static Future<UpdateResult> checkForUpdate() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final installed = packageInfo.version;

      final rows = await Supabase.instance.client
          .from('app_updates')
          .select()
          .eq('active', true)
          .order('id', ascending: true)
          .limit(1);

      if (rows.isEmpty) {
        return const UpdateResult(UpdateStatus.none, UpdateInfo.defaults());
      }

      final info = UpdateInfo.fromMap(
        (rows.first as Map).cast<String, dynamic>(),
        installed,
      );

      final belowMinVersion = _compareVersions(installed, info.minVersion) < 0;
      final belowLatestVersion = _compareVersions(installed, info.latestVersion) < 0;

      // Installed version meets the minimum requirement -> no update needed.
      if (!belowMinVersion && !belowLatestVersion) {
        return UpdateResult(UpdateStatus.none, info);
      }

      // Force the update when the app is below the hard minimum, or when the
      // admin has explicitly turned on force_update for the latest version.
      if (belowMinVersion || (belowLatestVersion && info.forceUpdate)) {
        return UpdateResult(UpdateStatus.force, info);
      }

      return UpdateResult(UpdateStatus.none, info);
    } catch (e) {
      debugPrint('Update check failed: $e');
      return const UpdateResult(UpdateStatus.none, UpdateInfo.defaults());
    }
  }

  /// Only `http`/`https` links are safe to hand to `launchUrl` as external
  /// apps. The `update_url` is admin-controlled, but this keeps a compromised
  /// value from launching arbitrary deep links / other schemes on devices.
  static bool isSafeStoreUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return false;
    return uri.isScheme('http') || uri.isScheme('https');
  }

  /// Compares dotted version strings like "1.2.3" or "1.2.3+45".
  /// Returns <0 when [a] < [b], 0 when equal, >0 when [a] > [b].
  static int _compareVersions(String a, String b) {
    final cleanA = a.split('+').first.trim();
    final cleanB = b.split('+').first.trim();
    final aParts = cleanA.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final bParts = cleanB.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final len = aParts.length > bParts.length ? aParts.length : bParts.length;
    for (var i = 0; i < len; i++) {
      final av = i < aParts.length ? aParts[i] : 0;
      final bv = i < bParts.length ? bParts[i] : 0;
      if (av != bv) return av - bv;
    }
    return 0;
  }
}
