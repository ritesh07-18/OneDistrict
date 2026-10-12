import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:onedistrict/config/mapbox_config.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/widgets/location_marker.dart';
import 'package:onedistrict/features/location/widgets/map_attribution.dart';
import 'package:onedistrict/features/location/widgets/mapbox_tile_layer.dart';

/// A small, non-interactive map centred on one coordinate.
///
/// Used on listing details to show where a listing is. When [onTap] is
/// supplied the whole tile becomes tappable (e.g. to open directions).
class LocationMapPreview extends StatelessWidget {
  const LocationMapPreview({
    super.key,
    required this.latitude,
    required this.longitude,
    this.height = 180,
    this.zoom,
    this.onTap,
    this.showAttribution = true,
    this.markerColor = const Color(0xFF2563EB),
  });

  final double latitude;
  final double longitude;
  final double height;
  final double? zoom;
  final VoidCallback? onTap;
  final bool showAttribution;
  final Color markerColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (!hasMapboxToken) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, color: scheme.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              'Map unavailable',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    final point = LatLng(latitude, longitude);
    final map = FlutterMap(
      options: MapOptions(
        initialCenter: point,
        initialZoom: zoom ?? MapConstants.previewZoom,
        minZoom: MapConstants.minZoom,
        maxZoom: MapConstants.maxZoom,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
      ),
      children: [
        const MapboxTileLayer(),
        MarkerLayer(
          markers: [
            Marker(
              point: point,
              width: 26,
              height: 26,
              child: LocationMarker(color: markerColor),
            ),
          ],
        ),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: onTap == null
                  ? map
                  : Material(
                      color: Colors.transparent,
                      child: InkWell(onTap: onTap, child: map),
                    ),
            ),
            if (showAttribution)
              const Positioned(right: 6, bottom: 4, child: MapAttribution()),
          ],
        ),
      ),
    );
  }
}
