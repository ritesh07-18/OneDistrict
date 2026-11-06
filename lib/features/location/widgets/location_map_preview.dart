import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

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
    final position = LatLng(latitude, longitude);

    final map = GoogleMap(
      initialCameraPosition: CameraPosition(
        target: position,
        zoom: zoom ?? 15.0,
      ),
      markers: {
        Marker(
          markerId: const MarkerId('preview_marker'),
          position: position,
        ),
      },
      zoomControlsEnabled: false,
      scrollGesturesEnabled: false,
      zoomGesturesEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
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
          ],
        ),
      ),
    );
  }
}
