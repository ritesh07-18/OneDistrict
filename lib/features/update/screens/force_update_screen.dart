import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/services/update_service.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';

/// Full-screen, non-dismissable screen shown while the installed app version
/// is out of date. The only way out is tapping "Update Now", which sends the
/// user straight to the OneDistrict page on the Play Store.
class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({super.key, required this.info});

  final UpdateInfo info;

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _opening = false;

  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.onedistrict.india';

  Future<void> _openStore() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    // Always go straight to the OneDistrict Play Store page. Fall back to the
    // admin-configured update URL only if the store link is unavailable.
    final configured = widget.info.updateUrl.trim();
    final url = (configured.isNotEmpty && UpdateService.isSafeStoreUrl(configured)
            ? configured
            : _playStoreUrl)
        .trim();

    setState(() => _opening = true);
    try {
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('update_open_error'))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('update_open_error'))),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final isHindi = Provider.of<LanguageProvider>(context).isHindi;
    final title = isHindi ? widget.info.titleHi : widget.info.titleEn;
    final message = isHindi ? widget.info.messageHi : widget.info.messageEn;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Card(
                  elevation: 10,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/logo.png',
                          height: 96,
                        ),
                        const SizedBox(height: 20),
                        Icon(
                          Icons.system_update_alt,
                          size: 56,
                          color: const Color(0xFF2563EB),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          title.isEmpty ? tr('update_required') : title,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0A2E8A),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          message.isNotEmpty
                              ? message
                              : tr('update_required_msg'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${tr('your_version')} ${widget.info.installedVersion}  \u2192  ${tr('new_version')} ${widget.info.latestVersion}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _opening ? null : _openStore,
                            icon: _opening
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: OneDistrictThreeDotLoader(
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.system_update_alt),
                            label: Text(tr('update_now')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('update_required_hint'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
