import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onedistrict/features/location/config/map_tile_source.dart';

/// The attribution the active tile provider's terms require on any map surface.
///
/// Rendered as a small chip in the corner of a map. Tapping opens the
/// provider's attribution page. Provider-agnostic: the text and link come from
/// [MapTiles.source].
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    final source = MapTiles.source;
    return GestureDetector(
      onTap: () async {
        if (await canLaunchUrl(source.attributionUri)) {
          await launchUrl(
            source.attributionUri,
            mode: LaunchMode.externalApplication,
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          source.attribution,
          style: const TextStyle(fontSize: 9, color: Colors.black87),
        ),
      ),
    );
  }
}
