import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/screens/event_details_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/features/location/config/geo_settings.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/utils/nearby.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/location/widgets/nearby_bar.dart';

/// Shows every published event as a tappable tile/grid. Used as the landing
/// screen after tapping a home banner, so users pick which event's tickets
/// they want before opening that event's details page.
class EventsBrowseScreen extends StatefulWidget {
  const EventsBrowseScreen({super.key});

  @override
  State<EventsBrowseScreen> createState() => _EventsBrowseScreenState();
}

class _EventsBrowseScreenState extends State<EventsBrowseScreen> {
  bool _loading = true;
  String? _error;
  List<Event> _events = [];
  bool _nearbyOnly = false;

  @override
  void initState() {
    super.initState();
    seo.set(
      title: 'Dandiya Night & Garba Night Tickets Balrampur | Event Ticket Booking | OneDistrict',
      description:
          'Browse and book Dandiya Night tickets, Garba Night tickets, Navratri event tickets and other event tickets online in Balrampur, UP with OneDistrict.',
    );
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await EventService.fetchActiveEvents();
      if (!mounted) return;
      setState(() {
        _events = events;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load events. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  /// Events filtered to the configured radius around the user's location.
  /// An event's own pin is used when present; otherwise its venue/town name is
  /// resolved to a known city centre so events that were never geolocated still
  /// take part in nearby discovery.
  List<Event> _visibleEvents(UserLocationProvider userLocation) {
    if (!_nearbyOnly || userLocation.location == null) return _events;
    final origin = userLocation.location!;
    final radius = GeoSettings.defaultRadiusForEvent;
    return _events.where((event) {
      final LatLng point = event.hasLocation
          ? LatLng(event.latitude!, event.longitude!)
          : Nearby.namedPoint(
              [event.venueName, event.venueAddress, event.location]);
      final d = Nearby.distanceKm(
        origin.latitude,
        origin.longitude,
        point.latitude,
        point.longitude,
      );
      return d <= radius;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Events'),
        actions: [
          Consumer<UserLocationProvider>(
            builder: (context, userLocation, _) => IconButton(
              tooltip: 'Change location',
              onPressed: () => showLocationSelector(context),
              icon: Icon(
                userLocation.hasLocation ? Icons.location_on : Icons.my_location,
              ),
            ),
          ),
        ],
      ),
      body: ResponsiveContent(
        maxWidth: 1000,
        child: _loading
            ? OneDistrictShimmerSkeleton.listingList()
            : _error != null
                ? _ErrorView(message: _error!, onRetry: _load)
                : Consumer<UserLocationProvider>(
                    builder: (context, userLocation, _) {
                      final visible = _visibleEvents(userLocation);
                      return Column(
                        children: [
                          const NearbyBar(),
                          if (userLocation.hasLocation)
                            SwitchListTile(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              title: Text(
                                'Nearby only (${GeoSettings.defaultRadiusForEvent.toStringAsFixed(0)} km)',
                              ),
                              value: _nearbyOnly,
                              onChanged: (v) => setState(() => _nearbyOnly = v),
                            ),
                          Expanded(
                            child: visible.isEmpty
                                ? _EmptyView(scheme: scheme, nearbyOnly: _nearbyOnly)
                                : RefreshIndicator(
                                    onRefresh: _load,
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        final small = constraints.maxWidth < 620;
                                        return GridView.builder(
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          padding: const EdgeInsets.all(16),
                                          gridDelegate:
                                              SliverGridDelegateWithMaxCrossAxisExtent(
                                            maxCrossAxisExtent: 330,
                                            mainAxisSpacing: 14,
                                            crossAxisSpacing: 14,
                                            mainAxisExtent:
                                                small ? 250 : 280,
                                          ),
                                          itemCount: visible.length,
                                          itemBuilder: (_, i) => _EventTile(
                                              event: visible[i],
                                              compact: small),
                                        );
                                      },
                                    ),
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final Event event;
  final bool compact;

  const _EventTile({required this.event, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bookable = event.isBookable;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => odPush(
          context,
          EventDetailsScreen(eventId: event.id),
          location: OdRoutes.eventDetail(event.id),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: compact ? 130 : 150,
                  width: double.infinity,
                  child: event.bannerImage.isNotEmpty
                      ? ListingNetworkImage(
                          imageUrl: firstImageUrl(event.bannerImage) ?? event.bannerImage,
                          reqWidth: 1200,
                          reqHeight: 675,
                          resize: 'contain',
                          fit: BoxFit.cover,
                        )
                      : _imageFallback(event, compact),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.55),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (event.status == 'active')
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _metaRow(
                    scheme,
                    Icons.calendar_month_outlined,
                    event.eventDate != null
                        ? formatEventDate(event.eventDate!, withYear: true)
                        : 'Date TBD',
                  ),
                  const SizedBox(height: 5),
                  _metaRow(
                    scheme,
                    Icons.location_on_outlined,
                    event.venueDisplay.isEmpty ? 'Venue TBD' : event.venueDisplay,
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          bookable ? 'Book tickets now' : 'Booking closed',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: bookable ? AppColors.primary : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: bookable ? AppColors.primary : scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaRow(ColorScheme scheme, IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Widget _imageFallback(Event event, bool compact) {
    return Container(
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF9333EA), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.confirmation_number, color: Colors.white, size: 34),
          const SizedBox(height: 6),
          Text(
            event.name,
            textAlign: TextAlign.center,
            maxLines: compact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final ColorScheme scheme;
  final bool nearbyOnly;

  const _EmptyView({required this.scheme, this.nearbyOnly = false});

  @override
  Widget build(BuildContext context) {
    final radius = GeoSettings.defaultRadiusForEvent.toStringAsFixed(0);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 90),
        Icon(Icons.event_busy_outlined, size: 56, color: scheme.onSurfaceVariant),
        const SizedBox(height: 14),
        Text(
          nearbyOnly ? 'No events within $radius km' : 'No events yet',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: scheme.onSurface),
        ),
        const SizedBox(height: 6),
        Text(
          nearbyOnly
              ? 'Turn off "Nearby only" to see all events.'
              : 'Events added by the organizer will appear here.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}