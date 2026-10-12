import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:onedistrict/config/mapbox_config.dart';

/// A [TileLayer] wired to Mapbox's raster tile endpoint.
///
/// Picks Mapbox's dark style in dark mode and the streets style otherwise, so
/// the map matches the app theme instead of glowing white on a dark screen.
class MapboxTileLayer extends StatelessWidget {
  const MapboxTileLayer({super.key, this.dark});

  /// Force a style. Defaults to following [Theme] brightness.
  final bool? dark;

  @override
  Widget build(BuildContext context) {
    final isDark = dark ?? Theme.of(context).brightness == Brightness.dark;
    return TileLayer(
      urlTemplate: mapboxRasterTileUrl(dark: isDark),
      userAgentPackageName: 'in.onedistrict.app',
      maxNativeZoom: 19,
      maxZoom: 20,
      tileProvider: NetworkTileProvider(),
    );
  }
}
