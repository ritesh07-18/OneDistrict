import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/config/mapbox_config.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/services/device_location_service.dart';
import 'package:onedistrict/features/location/services/mapbox_geocoding_service.dart';
import 'package:onedistrict/features/location/widgets/location_marker.dart';
import 'package:onedistrict/features/location/widgets/map_attribution.dart';
import 'package:onedistrict/features/location/widgets/map_tile_layer.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';

/// Full-screen Mapbox picker.
///
/// The user drops a pin either by tapping the map or by searching for a place.
/// Returns a [PickedLocation] via `Navigator.pop`, or `null` if dismissed.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.initialCenter,
    this.initialAddress,
  });

  /// Where to open the map. Defaults to the district centre.
  final LatLng? initialCenter;

  /// A previously-saved address to show until the pin is moved.
  final String? initialAddress;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  Timer? _debounce;
  late LatLng _point;
  late String _address;
  bool _reverseLoading = false;
  bool _searching = false;
  bool _locating = false;
  List<GeocodeResult> _results = const [];
  int _searchSeq = 0;

  String Function(String) get tr =>
      Provider.of<LanguageProvider>(context, listen: false).tr;

  @override
  void initState() {
    super.initState();
    _point = widget.initialCenter ?? MapConstants.districtCenter;
    _address = widget.initialAddress?.trim() ?? '';
    if (_address.isEmpty) _reverse(_point);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onMapTap(TapPosition _, LatLng point) {
    _searchFocus.unfocus();
    setState(() {
      _point = point;
      _address = '';
      _results = const [];
    });
    _reverse(point);
  }

  Future<void> _reverse(LatLng point) async {
    setState(() => _reverseLoading = true);
    final address = await MapboxGeocodingService.reverse(
      point.latitude,
      point.longitude,
    );
    if (!mounted || _point != point) return;
    setState(() {
      _address = address ?? '';
      _reverseLoading = false;
    });
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _runSearch(value));
  }

  Future<void> _runSearch(String query) async {
    final seq = ++_searchSeq;
    setState(() => _searching = true);
    final results =
        await MapboxGeocodingService.search(query, proximity: _point);
    if (!mounted || seq != _searchSeq) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  Future<void> _goToCurrentLocation() async {
    setState(() => _locating = true);
    final result = await DeviceLocationService.getCurrent();
    if (!mounted) return;
    setState(() => _locating = false);

    if (!result.ok) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
          content: Text(tr(result.messageKey)),
          action: (result.status ==
                      CurrentLocationStatus.permissionDeniedForever &&
                  !kIsWeb)
              ? SnackBarAction(
                  label: tr('open_settings'),
                  onPressed: DeviceLocationService.openSettings,
                )
              : null,
        ),
      );
      return;
    }

    final point = result.position!;
    setState(() {
      _point = point;
      _address = '';
      _results = const [];
    });
    _mapController.move(point, MapConstants.pickerZoom);
    _reverse(point);
  }

  void _selectResult(GeocodeResult result) {
    _searchFocus.unfocus();
    _searchController.text = result.placeName;
    setState(() {
      _point = result.point;
      _address = result.placeName;
      _results = const [];
    });
    _mapController.move(result.point, MapConstants.pickerZoom);
  }

  void _confirm() {
    // OneDistrict only serves Balrampur district — refuse pins outside it so
    // maps and "Get directions" never point hundreds of km away.
    if (!MapConstants.withinDistrict(_point.latitude, _point.longitude)) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(
              'Yeh location Balrampur district ke bahar hai. Kripya district ke andar location choose karein.'),
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      PickedLocation(
        latitude: _point.latitude,
        longitude: _point.longitude,
        address: _address,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canConfirm = _address.isNotEmpty || !_reverseLoading;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('set_location_on_map')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: !hasMapboxToken
          ? const _MissingTokenNotice()
          : Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _point,
                      initialZoom: MapConstants.pickerZoom,
                      minZoom: MapConstants.minZoom,
                      maxZoom: MapConstants.maxZoom,
                      onTap: _onMapTap,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                    ),
                    children: [
                      const MapTileLayer(),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _point,
                            width: 28,
                            height: 28,
                            child: const LocationMarker(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _buildSearchBar(scheme),
                    ),
                  ),
                ),
                if (_results.isNotEmpty)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 68,
                    left: 12,
                    right: 12,
                    child: _buildResults(scheme),
                  ),
                if (_results.isEmpty && !_searchFocus.hasFocus)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 74,
                    left: 0,
                    right: 0,
                    child: Center(child: _buildHintChip(scheme)),
                  ),
                Positioned(
                  right: 12,
                  bottom: 196,
                  child: _buildLocateButton(scheme),
                ),
                const Positioned(right: 8, bottom: 150, child: MapAttribution()),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: SafeArea(top: false, child: _buildConfirmPanel(scheme, canConfirm)),
                ),
              ],
            ),
    );
  }

  Widget _buildLocateButton(ColorScheme scheme) {
    return Tooltip(
      message: tr('use_my_location'),
      child: Material(
        elevation: 3,
        color: scheme.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _locating ? null : _goToCurrentLocation,
          child: SizedBox(
            height: 46,
            width: 46,
            child: _locating
                ? const Padding(
                    padding: EdgeInsets.all(13),
                    child: OneDistrictThreeDotLoader(),
                  )
                : const Icon(Icons.my_location, color: Color(0xFF2563EB)),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(ColorScheme scheme) {
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(14),
      color: scheme.surface,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        onChanged: _onSearchChanged,
        onSubmitted: (v) {
          if (v.trim().isNotEmpty) _runSearch(v);
        },
        decoration: InputDecoration(
          hintText: tr('search_place_hint'),
          prefixIcon: const Icon(Icons.search, color: Color(0xFF2563EB)),
          suffixIcon: _searching
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    height: 18,
                    width: 18,
                    child: OneDistrictThreeDotLoader(),
                  ),
                )
              : (_searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _results = const []);
                      },
                    )
                  : null),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildResults(ColorScheme scheme) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(14),
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: _results.length,
          separatorBuilder: (_, _) => Divider(height: 1, color: scheme.outlineVariant),
          itemBuilder: (context, i) {
            final r = _results[i];
            return ListTile(
              dense: true,
              leading: const Icon(Icons.place_outlined, color: Color(0xFF2563EB)),
              title: Text(
                r.placeName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14),
              ),
              onTap: () => _selectResult(r),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHintChip(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.touch_app_outlined, size: 15, color: Color(0xFF2563EB)),
          const SizedBox(width: 6),
          Text(
            tr('tap_map_to_pick'),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmPanel(ColorScheme scheme, bool canConfirm) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(16),
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.location_on, color: Color(0xFF2563EB), size: 18),
                const SizedBox(width: 6),
                Text(
                  tr('selected_location'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_reverseLoading)
              Row(
                children: [
                  const SizedBox(
                    height: 14,
                    width: 14,
                    child: OneDistrictThreeDotLoader(),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tr('getting_address'),
                    style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                  ),
                ],
              )
            else
              Text(
                _address.isEmpty
                    ? '${_point.latitude.toStringAsFixed(5)}, ${_point.longitude.toStringAsFixed(5)}'
                    : _address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, height: 1.35),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: canConfirm ? _confirm : null,
                icon: const Icon(Icons.check_circle_outline, size: 20),
                label: Text(
                  tr('use_this_location'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingTokenNotice extends StatelessWidget {
  const _MissingTokenNotice();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              'Map unavailable',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Set MAPBOX_ACCESS_TOKEN in .env to enable the map.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
