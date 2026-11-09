import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:provider/provider.dart';
import 'package:onedistrict/config/google_maps_config.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/services/device_location_service.dart';
import 'package:onedistrict/features/location/services/google_geocoding_service.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';

/// Full-screen Google Maps picker.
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
  final gmaps.LatLng? initialCenter;

  /// A previously-saved address to show until the pin is moved.
  final String? initialAddress;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  gmaps.GoogleMapController? _mapController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  Timer? _debounce;
  gmaps.LatLng _point = gmaps.LatLng(
    MapConstants.districtCenter.latitude,
    MapConstants.districtCenter.longitude,
  );
  String _address = '';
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
    _point = widget.initialCenter ?? gmaps.LatLng(MapConstants.districtCenter.latitude, MapConstants.districtCenter.longitude);
    _address = widget.initialAddress?.trim() ?? '';
    if (_address.isEmpty) _reverse(_point);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapTap(gmaps.LatLng point) {
    _searchFocus.unfocus();
    setState(() {
      _point = point;
      _address = '';
      _results = const [];
    });
    _reverse(point);
  }

  Future<void> _reverse(gmaps.LatLng point) async {
    setState(() => _reverseLoading = true);
    final address = await GoogleGeocodingService.reverse(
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
        await GoogleGeocodingService.search(query);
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
        ),
      );
      return;
    }

    final latLng = result.position!;
    final point = gmaps.LatLng(latLng.latitude, latLng.longitude);
    setState(() {
      _point = point;
      _address = '';
      _results = const [];
    });
    _mapController?.animateCamera(gmaps.CameraUpdate.newLatLngZoom(point, MapConstants.pickerZoom));
    _reverse(point);
  }

  void _selectResult(GeocodeResult result) {
    _searchFocus.unfocus();
    _searchController.text = result.placeName;
    final point = gmaps.LatLng(result.point.latitude, result.point.longitude);
    setState(() {
      _point = point;
      _address = result.placeName;
      _results = const [];
    });
    _mapController?.animateCamera(gmaps.CameraUpdate.newLatLngZoom(point, MapConstants.pickerZoom));
  }

  void _confirm() {
    if (!MapConstants.withinDistrict(_point.latitude, _point.longitude)) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 3),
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
      body: Stack(
        children: [
          Positioned.fill(
            child: gmaps.GoogleMap(
              initialCameraPosition: gmaps.CameraPosition(
                target: _point,
                zoom: MapConstants.pickerZoom,
              ),
              onMapCreated: (controller) => _mapController = controller,
              onTap: _onMapTap,
              markers: {
                gmaps.Marker(
                  markerId: const gmaps.MarkerId('picked_location'),
                  position: _point,
                ),
              },
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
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
          Positioned(
            right: 12,
            bottom: 196,
            child: _buildLocateButton(scheme),
          ),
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
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _results = const []);
                      },
                    )
                  : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildResults(ColorScheme scheme) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      color: scheme.surface,
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _results.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final r = _results[index];
          return ListTile(
            leading: const Icon(Icons.place, color: Color(0xFF2563EB)),
            title: Text(r.placeName, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () => _selectResult(r),
          );
        },
      ),
    );
  }

  Widget _buildConfirmPanel(ColorScheme scheme, bool canConfirm) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.location_pin, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _address.isEmpty ? tr('fetching_address') : _address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: _address.isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
                    ),
                  ),
                ),
                if (_reverseLoading)
                  const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: canConfirm ? _confirm : null,
              child: Text(tr('confirm_location')),
            ),
          ],
        ),
      ),
    );
  }
}
