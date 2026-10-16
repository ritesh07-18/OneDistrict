import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Mapbox access-token resolution.
///
/// Mirrors `supabase_config.dart`: `--dart-define` wins (required for web
/// builds, since Hostinger refuses to serve the bundled `.env` asset), then
/// the local `.env`, then empty.
///
/// The token is a **public** `pk.…` token — it is safe to ship inside the
/// client bundle. It should be restricted to the deployment URLs in the
/// Mapbox dashboard, but it is never a secret.
const String _envMapboxToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');

String get mapboxAccessToken => _envMapboxToken.isNotEmpty
    ? _envMapboxToken
    : (dotenv.isInitialized ? (dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '') : '');

/// Whether a token is configured. Screens should degrade gracefully (show a
/// message instead of a broken map) when this is false.
bool get hasMapboxToken => mapboxAccessToken.isNotEmpty;

/// Raster tile template for a Mapbox style.
///
/// Uses the classic `styles/v1/{user}/{style}/tiles/{size}/{z}/{x}/{y}`
/// raster endpoint, which renders any style (streets, satellite, dark…) to
/// PNGs. [flutter_map] speaks XYZ, so the Mapbox `{z}/{x}/{y}` slots map
/// straight through. `@2x` requests retina tiles; `256` keeps the tile grid
/// the standard size.
String mapboxRasterTileUrl({bool dark = false}) {
  final style = dark ? 'dark-v11' : 'streets-v12';
  return 'https://api.mapbox.com/styles/v1/mapbox/$style/tiles/256/{z}/{x}/{y}@2x'
      '?access_token=$mapboxAccessToken';
}
