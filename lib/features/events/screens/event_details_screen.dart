import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/services/mapbox_geocoding_service.dart';
import 'package:onedistrict/features/location/utils/map_links.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/features/auth/utils/auth_gate.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/screens/ticket_selection_screen.dart';

/// Data-driven Event Details page. Every visible value comes from Supabase â€”
/// nothing (name, venue, date, price) is hardcoded, so any future event works
/// with this same screen.
class EventDetailsScreen extends StatefulWidget {
  final String eventId;

  const EventDetailsScreen({super.key, required this.eventId});

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  Event? _event;
  List<EventTicketType> _ticketTypes = [];
  EventPaymentSettings _paymentSettings = const EventPaymentSettings(
    id: '',
    eventId: '',
    paymentMethod: 'gateway',
    upiId: '',
    upiQrImage: '',
    bankDetails: '',
    instructions: '',
    gatewayEnabled: true,
    gatewayProvider: 'razorpay',
    gatewayMerchantId: '',
    currency: 'INR',
  );
  bool _loading = true;
  String? _error;
  LatLng? _resolvedPoint;

  @override
  void initState() {
    super.initState();
    seo.set(
      title: 'Dandiya Night, Garba Night & Event Ticket Booking in Balrampur | OneDistrict',
      description:
          'Book event tickets online in Balrampur - Dandiya Night tickets, Garba Night tickets and Navratri event tickets with OneDistrict ticket booking.',
    );
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        EventService.fetchEvent(widget.eventId),
        EventService.fetchTicketTypes(widget.eventId),
        EventService.fetchPaymentSettings(widget.eventId),
      ]);
      if (!mounted) return;
      final event = results[0] as Event;
      seo.set(
        title:
            '${event.name} Ticket Booking in ${event.venueDisplay} - Dandiya Night & Garba Night | OneDistrict',
        description:
            'Book ${event.name} tickets online at ${event.venueDisplay}, Balrampur. Secure Dandiya Night and Garba Night ticket booking with OneDistrict.',
      );
      setState(() {
        _event = event;
        _ticketTypes = (results[1] as List<dynamic>).cast<EventTicketType>();
        _paymentSettings = results[2] as EventPaymentSettings;
        _loading = false;
      });
      _resolveVenue(event);
    } on EventException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.code == 'EVENT_NOT_FOUND'
            ? 'This event is no longer available.'
            : 'Could not load event. Please try again.';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Network error. Could not load event.';
        _loading = false;
      });
    }
  }

  /// Events created without a dropped pin have no stored coordinates. Geocode
  /// the venue text (best-effort) so the page can still show a map and let the
  /// visitor open directions to the real location.
  Future<void> _resolveVenue(Event event) async {
    if (event.hasLocation) return;
    final query = _venueQuery(event);
    if (query.isEmpty) return;
    final resolved = await MapboxGeocodingService.resolve(
      query,
      proximity: MapConstants.centerForCity(event.location),
    );
    if (!mounted || resolved == null) return;
    setState(() => _resolvedPoint = resolved.point);
  }

  String _venueQuery(Event event) =>
      [event.venueName, event.venueAddress, event.location]
          .where((s) => s.trim().isNotEmpty)
          .join(', ');

  Future<void> _startBooking() async {
    if (!await requireLogin(context)) return;
    if (!mounted) return;

    final event = _event;
    if (event == null) return;
    final totalAvailable = _ticketTypes.fold<int>(0, (sum, t) => sum + t.available);
    if (totalAvailable <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('This event is sold out.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TicketSelectionScreen(
          event: event,
          ticketTypes: _ticketTypes,
          paymentSettings: _paymentSettings,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Event Details')),
      body: ResponsiveContent(
        maxWidth: 1000,
        child: _loading
            ? OneDistrictShimmerSkeleton.listingList()
            : _error != null
                ? _ErrorView(message: _error!, onRetry: _load)
                : _buildBody(context, scheme),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme scheme) {
    final event = _event!;
    final tr = Provider.of<LanguageProvider>(context).tr;
    final LatLng? point = event.hasLocation
        ? LatLng(event.latitude!, event.longitude!)
        : _resolvedPoint;
    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  height: 230,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF9333EA), Color(0xFF2563EB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
                  child: event.bannerImage.isNotEmpty
                      ? ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(28),
                          ),
                          child: ListingNetworkImage(
                            imageUrl: firstImageUrl(event.bannerImage) ?? event.bannerImage,
                            reqWidth: 1200,
                            reqHeight: 675,
                            resize: 'contain',
                            fit: BoxFit.cover,
                          ),
                        )
                      : _BannerFallback(event: event),
                ),
                if (event.bannerImage.isNotEmpty)
                  Container(
                    height: 230,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(28),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.center,
                        colors: [
                          Colors.black.withValues(alpha: 0.6),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  left: 16,
                  bottom: 14,
                  right: 16,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _typeLabel(event.type),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _InfoRow(
                    icon: Icons.location_on,
                    color: AppColors.danger,
                    text: event.venueAddress.isNotEmpty
                        ? event.venueAddress
                        : (event.location.isNotEmpty ? event.location : 'Venue TBD'),
                    bold: true,
                  ),
                  if (event.eventDate != null) ...[
                    const SizedBox(height: 10),
                    _InfoRow(
                      icon: Icons.calendar_month,
                      color: AppColors.primary,
                      text: formatEventDate(event.eventDate!),
                      bold: true,
                    ),
                  ],
                  if (event.startTime != null) ...[
                    const SizedBox(height: 10),
                    _InfoRow(
                      icon: Icons.schedule,
                      color: AppColors.purple,
                      text: formatTime(event.startTime) +
                          (event.endTime != null ? ' - ${formatTime(event.endTime)}' : ''),
                      bold: true,
                    ),
                  ],
                  const SizedBox(height: 22),
                  if (event.description.trim().isNotEmpty)
                    _SectionCard(
                      title: 'About this event',
                      icon: Icons.description_outlined,
                      child: Text(
                        event.description,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (event.venueName.isNotEmpty || event.location.isNotEmpty)
                    _SectionCard(
                      title: 'Venue',
                      icon: Icons.maps_home_work_outlined,
                      child: Text(
                        event.venueName.isNotEmpty
                            ? '${event.venueName}${event.venueAddress.isNotEmpty ? ', ${event.venueAddress}' : ''}'
                            : event.location,
                        style: TextStyle(
                          fontSize: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (point != null)
                    _SectionCard(
                      title: 'Location',
                      icon: Icons.map_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LocationMapPreview(
                            latitude: point.latitude,
                            longitude: point.longitude,
                            markerColor: AppColors.primary,
                            onTap: () =>
                                MapLinks.openPlace(point.latitude, point.longitude),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => MapLinks.openDirections(
                                point.latitude, point.longitude),
                            icon: const Icon(Icons.directions_outlined, size: 18),
                            label: const Text('Get directions'),
                          ),
                        ],
                      ),
                    )
                  else if (_venueQuery(event).isNotEmpty)
                    _SectionCard(
                      title: 'Location',
                      icon: Icons.map_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _venueQuery(event),
                            style: TextStyle(
                              fontSize: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () =>
                                MapLinks.openQuery(_venueQuery(event)),
                            icon: const Icon(Icons.directions_outlined, size: 18),
                            label: const Text('Get directions'),
                          ),
                        ],
                      ),
                    ),
                  if (event.organizerName.isNotEmpty)
                    _SectionCard(
                      title: 'Organizer',
                      icon: Icons.support_agent,
                      child: Text(
                        event.organizerName +
                            (event.organizerContact.isNotEmpty
                                ? '\n${event.organizerContact}'
                                : ''),
                        style: TextStyle(
                          fontSize: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  Text(
                    'Ticket Prices',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: scheme.onSurface),
                  ),
                  const SizedBox(height: 10),
                  if (_ticketTypes.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Ticket types will be announced soon.',
                        style: TextStyle(fontSize: 14),
                      ),
                    )
                  else ...[
                    for (final tt in _ticketTypes) _TicketPriceCard(tt: tt),
                    const SizedBox(height: 20),
                    _buildBookButton(context, tr),
                    const SizedBox(height: 24),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'dandiya':
        return 'Dandiya Night';
      case 'concert':
        return 'Live Concert';
      case 'movie':
        return 'Cinema Show';
      case 'sports':
        return 'Sports Event';
      case 'exhibition':
        return 'Exhibition';
      case 'workshop':
        return 'Workshop';
      case 'college':
        return 'College Event';
      case 'cultural':
        return 'Cultural Event';
      default:
        return 'Event';
    }
  }

  Widget _buildBookButton(BuildContext context, String Function(String) tr) {
    final totalAvailable = _ticketTypes.fold<int>(0, (sum, t) => sum + t.available);
    final bookable = _ticketTypes.isNotEmpty &&
        _event!.isBookable &&
        totalAvailable > 0;
    if (!bookable) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.statusTint(context, AppColors.statusCancelled(context)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.block, color: AppColors.statusCancelled(context)),
            const SizedBox(width: 8),
            const Text(
              'Booking closed for this event',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        onPressed: _startBooking,
        icon: const Icon(Icons.confirmation_number),
        label: const Text(
          'BOOK TICKET',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}

class _BannerFallback extends StatelessWidget {
  final Event event;
  const _BannerFallback({required this.event});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.confirmation_number, color: Colors.white, size: 54),
          const SizedBox(height: 10),
          Text(
            event.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final bool bold;

  const _InfoRow({
    required this.icon,
    required this.color,
    required this.text,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _TicketPriceCard extends StatelessWidget {
  final EventTicketType tt;
  const _TicketPriceCard({required this.tt});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tt.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  if (tt.ageRule.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      tt.ageRule,
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            Text(
              formatINR(tt.price),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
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
            Icon(Icons.wifi_off, size: 52, color: scheme.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}