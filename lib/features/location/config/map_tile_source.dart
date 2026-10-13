import 'package:onedistrict/config/mapbox_config.dart';

/// Light or dark map rendering.
enum MapStyle { light, dark }

/// A swappable source of raster map tiles.
///
/// OneDistrict ships Mapbox today. Every map surface talks to tiles through
/// this interface (see `MapTileLayer`), so moving to another provider later is
/// a one-line change in [MapTiles.source] rather than a screen-by-screen
/// rewrite.
abstract class MapTileSource {
  const MapTileSource();

  /// Stable id, e.g. `mapbox`.
  String get id;

  /// Whether the source has the credentials it needs to serve tiles.
  bool get isConfigured;

  /// XYZ raster template for the given [style].
  String urlTemplate(MapStyle style);

  /// Mandatory attribution string shown on every map surface.
  String get attribution;

  /// Where tapping the attribution should go.
  Uri get attributionUri;
}

/// Mapbox Streets / Dark raster tiles.
class MapboxTileSource extends MapTileSource {
  const MapboxTileSource();

  @override
  String get id => 'mapbox';

  @override
  bool get isConfigured => hasMapboxToken;

  @override
  String urlTemplate(MapStyle style) =>
      mapboxRasterTileUrl(dark: style == MapStyle.dark);

  @override
  String get attribution => '© Mapbox \u00a9 OpenStreetMap';

  @override
  Uri get attributionUri => Uri.parse('https://www.mapbox.com/about/maps/');
}

/// Registry holding the active tile [source].
class MapTiles {
  MapTiles._();

  /// The active provider. Swap this single line to change providers.
  static const MapTileSource source = MapboxTileSource();
}
