import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/services/mapbox_geocoding_service.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/admin/ticket_type_edit_sheet.dart';

/// Admin: create / edit an event. No hardcoded values — every field maps
/// directly to the `events` table.
class AdminEventFormScreen extends StatefulWidget {
  final Event? event;

  const AdminEventFormScreen({super.key, this.event});

  @override
  State<AdminEventFormScreen> createState() => _AdminEventFormScreenState();
}

class _AdminEventFormScreenState extends State<AdminEventFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _banner;
  late final TextEditingController _desc;
  late final TextEditingController _venueName;
  late final TextEditingController _venueAddress;
  late final TextEditingController _location;
  late final TextEditingController _organizerName;
  late final TextEditingController _organizerContact;
  late final TextEditingController _maxPerOrder;

  List<EventTicketType> _ticketTypes = [];

  String _type = 'dandiya';
  String _status = 'draft';
  bool _featured = false;
  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  PickedLocation? _picked;

  bool _saving = false;

  bool get _isEdit => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _code = TextEditingController(text: e?.eventCode ?? '');
    _name = TextEditingController(text: e?.name ?? '');
    _banner = TextEditingController(text: e?.bannerImage ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _venueName = TextEditingController(text: e?.venueName ?? '');
    _venueAddress = TextEditingController(text: e?.venueAddress ?? '');
    _location = TextEditingController(text: e?.location ?? '');
    _organizerName = TextEditingController(text: e?.organizerName ?? '');
    _organizerContact = TextEditingController(text: e?.organizerContact ?? '');
    _maxPerOrder = TextEditingController(text: '${e?.maxTicketsPerOrder ?? 10}');
    _type = e?.type ?? 'dandiya';
    _status = e?.status ?? 'draft';
    _featured = e?.featuredOnHome ?? false;
    _date = e?.eventDate != null ? DateTime.tryParse(e!.eventDate!) : null;
    _start = _parseTime(e?.startTime);
    _end = _parseTime(e?.endTime);
    if (e != null && e.hasLocation) {
      _picked = PickedLocation(latitude: e.latitude!, longitude: e.longitude!);
    }
    if (widget.event != null) _loadTicketTypes();
  }

  Future<void> _loadTicketTypes() async {
    try {
      final types = await EventService.fetchAllTicketTypes(widget.event!.id);
      if (!mounted) return;
      setState(() {
        _ticketTypes = types;
      });
    } catch (_) {
      // Ticket list stays hidden if it can't load; the event can still be
      // edited and ticket types can be managed on the event's settings page.
    }
  }

  TimeOfDay? _parseTime(String? t) {
    if (t == null || t.isEmpty) return null;
    final parts = t.split(':');
    if (parts.length < 2) return null;
    return TimeOfDay(hour: int.tryParse(parts[0]) ?? 0, minute: int.tryParse(parts[1]) ?? 0);
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _banner.dispose();
    _desc.dispose();
    _venueName.dispose();
    _venueAddress.dispose();
    _location.dispose();
    _organizerName.dispose();
    _organizerContact.dispose();
    _maxPerOrder.dispose();
    super.dispose();
  }

  String _fmtTime(TimeOfDay? t) => t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  Future<void> _openTicketTypeForm({EventTicketType? tt}) async {
    if (widget.event == null) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => TicketTypeEditSheet(
        eventId: widget.event!.id,
        existing: tt,
        onSaved: _loadTicketTypes,
      ),
    );
  }

  Future<void> _deleteTicketType(EventTicketType tt) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete ticket type?'),
        content: Text('"${tt.name}" will be removed. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await EventService.deleteTicketType(tt.id);
      await _loadTicketTypes();
    } on EventException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
        content: Text(e.code == 'TICKET_TYPE_HAS_SOLD'
            ? 'This type has sold tickets and cannot be deleted. Pause it instead.'
            : 'Could not delete.'),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not delete the ticket type.')),
      );
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now.subtract(const Duration(days: 90)),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (isStart ? _start : _end) ?? const TimeOfDay(hour: 19, minute: 0),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _start = picked;
        } else {
          _end = picked;
        }
      });
    }
  }

  Future<void> _pickVenueLocation() async {
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initialCenter: _picked?.latLng),
      ),
    );
    if (result != null) setState(() => _picked = result);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      // Identify the actual location when the admin didn't drop a pin: geocode
      // the typed venue address so the event gets real coordinates and buyers
      // can open directions to it.
      var latitude = _picked?.latitude;
      var longitude = _picked?.longitude;
      if (latitude == null || longitude == null) {
        final query = [
          _venueAddress.text.trim(),
          _location.text.trim(),
        ].where((s) => s.isNotEmpty).join(', ');
        final resolved = await MapboxGeocodingService.resolve(
          query,
          proximity: MapConstants.districtCenter,
        );
        if (resolved != null) {
          latitude = resolved.point.latitude;
          longitude = resolved.point.longitude;
        }
      }

      await EventService.saveEvent(
        eventId: widget.event?.id,
        eventCode: _code.text.trim(),
        name: _name.text.trim(),
        type: _type,
        bannerImage: _banner.text.trim(),
        description: _desc.text.trim(),
        venueName: _venueName.text.trim(),
        venueAddress: _venueAddress.text.trim(),
        location: _location.text.trim(),
        eventDate: _date != null
            ? '${_date!.year.toString().padLeft(4, '0')}-${_date!.month.toString().padLeft(2, '0')}-${_date!.day.toString().padLeft(2, '0')}'
            : null,
        startTime: _start == null ? null : _fmtTime(_start),
        endTime: _end == null ? null : _fmtTime(_end),
        organizerName: _organizerName.text.trim(),
        organizerContact: _organizerContact.text.trim(),
        status: _status,
        featuredOnHome: _featured,
        maxTicketsPerOrder: int.tryParse(_maxPerOrder.text.trim()) ?? 10,
        latitude: latitude,
        longitude: longitude,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on EventException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      String msg;
      switch (e.code) {
        case 'EVENT_CODE_REQUIRED':
          msg = 'Event code is required.';
        case 'EVENT_CODE_EXISTS':
          msg = 'This event code is already in use.';
        case 'EVENT_NOT_FOUND':
          msg = 'The event no longer exists.';
        case 'UNAUTHORIZED':
          msg = 'You are not authorized to save events.';
        default:
          // Surface the real server error (e.g. invalid date/time cast)
          // so mistakes are easy to spot instead of a vague message.
          msg = e.raw.contains('Could not save')
              ? 'Could not save the event. Please try again.'
              : e.raw.replaceFirst('Exception: ', '');
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not save the event. Check your connection.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Event' : 'New Event')),
      body: _saving
          ? const Center(child: OneDistrictThreeDotLoader())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Event Name *', prefixIcon: Icon(Icons.event)),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Event name is required' : null,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Event Type', prefixIcon: Icon(Icons.category)),
                    items: const [
                      DropdownMenuItem(value: 'dandiya', child: Text('Dandiya Night')),
                      DropdownMenuItem(value: 'concert', child: Text('Live Concert')),
                      DropdownMenuItem(value: 'movie', child: Text('Cinema / Movie')),
                      DropdownMenuItem(value: 'sports', child: Text('Sports Event')),
                      DropdownMenuItem(value: 'exhibition', child: Text('Exhibition')),
                      DropdownMenuItem(value: 'workshop', child: Text('Workshop')),
                      DropdownMenuItem(value: 'college', child: Text('College Event')),
                      DropdownMenuItem(value: 'cultural', child: Text('Cultural Event')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (v) => setState(() => _type = v ?? 'dandiya'),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status', prefixIcon: Icon(Icons.toggle_on_outlined)),
                    items: const [
                      DropdownMenuItem(value: 'draft', child: Text('Draft')),
                      DropdownMenuItem(value: 'active', child: Text('Active (public)')),
                      DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                      DropdownMenuItem(value: 'completed', child: Text('Completed')),
                      DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? 'draft'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    enabled: !_isEdit,
                    decoration: const InputDecoration(
                      labelText: 'Event Code * (e.g. DN)',
                      helperText: 'Short code used inside ticket numbers. Cannot change after creation.',
                      prefixIcon: Icon(Icons.tag),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _banner,
                    decoration: const InputDecoration(
                      labelText: 'Banner image URL',
                      helperText: 'Upload to the listings bucket and paste its public URL.',
                      prefixIcon: Icon(Icons.image_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _desc,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Description', prefixIcon: Icon(Icons.description_outlined)),
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('VENUE'),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _venueName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Venue Name', prefixIcon: Icon(Icons.location_city)),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _venueAddress,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Venue Address', prefixIcon: Icon(Icons.map_outlined)),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _location,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Location / Area', prefixIcon: Icon(Icons.place_outlined)),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickVenueLocation,
                          icon: const Icon(Icons.map),
                          label: Text(
                            _picked == null
                                ? 'Pin venue on map'
                                : '${_picked!.latitude.toStringAsFixed(4)}, '
                                    '${_picked!.longitude.toStringAsFixed(4)}',
                          ),
                        ),
                      ),
                      if (_picked != null)
                        IconButton(
                          tooltip: 'Clear pin',
                          onPressed: () => setState(() => _picked = null),
                          icon: const Icon(Icons.clear, color: AppColors.danger),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('DATE & TIME'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_month),
                          label: Text(_date == null ? 'Pick date' : formatEventDate(_dateString(), withYear: true)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isStart: true),
                          icon: const Icon(Icons.schedule),
                          label: Text(_start == null ? 'Start time' : _start!.format(context)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isStart: false),
                          icon: const Icon(Icons.schedule),
                          label: Text(_end == null ? 'End time' : _end!.format(context)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('ORGANIZER'),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _organizerName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Organizer Name', prefixIcon: Icon(Icons.support_agent)),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _organizerContact,
                    decoration: const InputDecoration(labelText: 'Organizer Contact', prefixIcon: Icon(Icons.phone_outlined)),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _maxPerOrder,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max tickets / order',
                      prefixIcon: Icon(Icons.numbers),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Featured on home'),
                    value: _featured,
                    onChanged: (v) => setState(() => _featured = v),
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('TICKETS'),
                  const SizedBox(height: 4),
                  Text(
                    _isEdit
                        ? 'Ticket types, prices, age rules and stock are all editable here.'
                        : 'Save the event first, then add ticket types here or from Event Settings.',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  if (_isEdit && _ticketTypes.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('No ticket types yet. Tap "Add Ticket Type" below to start selling.'),
                    )
                  else
                    for (final tt in _ticketTypes) _ticketTypeCard(tt),
                  if (_isEdit) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openTicketTypeForm(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Ticket Type'),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('SAVE EVENT', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  String _dateString() {
    final d = _date!;
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Widget _ticketTypeCard(EventTicketType tt) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 14, right: 4),
        leading: Icon(Icons.sell_outlined, color: tt.active ? AppColors.success : scheme.onSurfaceVariant),
        title: Text(tt.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    tt.active
                        ? '${formatINR(tt.price)} · ${tt.soldQuantity}/${tt.totalQuantity <= 0 ? '∞' : tt.totalQuantity}'
                        : 'Inactive',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            if (tt.ageRule.isNotEmpty)
              Text('Age: ${tt.ageRule}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            if (tt.description.isNotEmpty && tt.description != tt.ageRule)
              Text(tt.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Edit',
              onPressed: () => _openTicketTypeForm(tt: tt),
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Delete',
              onPressed: () => _deleteTicketType(tt),
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: AppColors.primary,
      ),
    );
  }
}