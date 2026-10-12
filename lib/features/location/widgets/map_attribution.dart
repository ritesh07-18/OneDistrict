import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// The attribution Mapbox's terms require on any map surface.
///
/// Rendered as a small chip in the corner of a map. Tapping opens Mapbox's
/// attribution page.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri.parse('https://www.mapbox.com/about/maps/');
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text(
          '© Mapbox © OpenStreetMap',
          style: TextStyle(fontSize: 9, color: Colors.black87),
        ),
      ),
    );
  }
}
