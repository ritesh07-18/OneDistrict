import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:onedistrict/features/location/config/map_tile_source.dart';

/// Raster tile layer for the active [MapTiles.source].
///
/// Screens never reference a provider directly - they place a [MapTileLayer]
/// and this widget resolves the correct URL template, following the app's
/// brightness unless a [style] is forced.
class MapTileLayer extends StatelessWidget {
  const MapTileLayer({super.key, this.style});

  /// Force a style. Defaults to following [Theme] brightness.
  final MapStyle? style;

  @override
  Widget build(BuildContext context) {
    final resolved = style ??
        (Theme.of(context).brightness == Brightness.dark
            ? MapStyle.dark
            : MapStyle.light);
    return TileLayer(
      urlTemplate: MapTiles.source.urlTemplate(resolved),
      userAgentPackageName: 'in.onedistrict.app',
      maxNativeZoom: 19,
      maxZoom: 20,
      tileProvider: NetworkTileProvider(),
    );
  }
}
