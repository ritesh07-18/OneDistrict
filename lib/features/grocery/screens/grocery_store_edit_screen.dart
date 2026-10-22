import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';
import 'package:onedistrict/features/grocery/screens/grocery_delivery_zones_screen.dart';

class GroceryStoreEditScreen extends StatefulWidget {
  final GroceryStore? store;
  const GroceryStoreEditScreen({super.key, this.store});

  bool get isNew => store == null;

  @override
  State<GroceryStoreEditScreen> createState() => _GroceryStoreEditScreenState();
}

class _GroceryStoreEditScreenState extends State<GroceryStoreEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _nextOpenCtrl;
  late final TextEditingController _deliveryInfoCtrl;
  late final TextEditingController _windowCtrl;
  late final TextEditingController _radiusCtrl;
  late final TextEditingController _minOrderCtrl;
  late final TextEditingController _openingHoursCtrl;
  late final TextEditingController _closingHoursCtrl;
  late final TextEditingController _gstinCtrl;
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  String _imageUrl = '';
  bool _open = true;
  bool _deliveryAvailable = true;
  bool _saving = false;
  double? _lat;
  double? _lng;

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    _nameCtrl = TextEditingController(text: s?.name ?? '');
    _locationCtrl = TextEditingController(text: s?.location ?? '');
    _phoneCtrl = TextEditingController(text: s?.phone ?? '');
    _descCtrl = TextEditingController(text: s?.description ?? '');
    _imageUrl = s?.imageUrl ?? '';
    _nextOpenCtrl = TextEditingController(text: s?.nextOpenTime ?? '');
    _deliveryInfoCtrl = TextEditingController(text: s?.deliveryInfo ?? '');
    _windowCtrl = TextEditingController(text: s?.expectedDeliveryWindow ?? '');
    _radiusCtrl = TextEditingController(text: (s?.serviceRadiusKm ?? 5).toString());
    _minOrderCtrl = TextEditingController(text: (s?.minimumOrderValue ?? 0).toStringAsFixed(2));
    _openingHoursCtrl = TextEditingController(text: s?.openingHours ?? '');
    _closingHoursCtrl = TextEditingController(text: s?.closingHours ?? '');
    _gstinCtrl = TextEditingController(text: s?.gstin ?? '');
    _open = s?.operatingStatus != 'closed';
    _deliveryAvailable = s?.deliveryAvailable ?? true;
    _lat = s?.latitude;
    _lng = s?.longitude;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _phoneCtrl.dispose();
    _descCtrl.dispose();
    _nextOpenCtrl.dispose();
    _deliveryInfoCtrl.dispose();
    _windowCtrl.dispose();
    _radiusCtrl.dispose();
    _minOrderCtrl.dispose();
    _openingHoursCtrl.dispose();
    _closingHoursCtrl.dispose();
    _gstinCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final src = await showModalBottomSheet<ImageSource?>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(tr('od_pick_image')),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(tr('od_take_photo')),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (src == null) return;
    try {
      final picked = await _picker.pickImage(source: src, maxWidth: 2048, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _imageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)),
            backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  Future<void> _removeImage() async {
    if (_imageBytes == null && _imageUrl.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(Provider.of<LanguageProvider>(ctx, listen: false).tr('od_remove_image')),
        content: Text(Provider.of<LanguageProvider>(ctx, listen: false).tr('od_remove_image_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(Provider.of<LanguageProvider>(ctx, listen: false).tr('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(Provider.of<LanguageProvider>(ctx, listen: false).tr('od_remove_image')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _imageBytes = null;
        _imageUrl = '';
      });
    }
  }

  Future<void> _pickOnMap() async {
    final picked = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialCenter:
              (_lat != null && _lng != null) ? LatLng(_lat!, _lng!) : null,
          initialAddress: _locationCtrl.text.trim(),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _lat = picked.latitude;
      _lng = picked.longitude;
      if (picked.address.trim().isNotEmpty) {
        _locationCtrl.text = picked.address.trim();
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_deliveryAvailable && (_lat == null || _lng == null)) {
      final trLoc = Provider.of<LanguageProvider>(context, listen: false).tr;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
          content: Text(trLoc('od_store_location_required')),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final radius = double.tryParse(_radiusCtrl.text.trim()) ?? 5;
      final minOrder = double.tryParse(_minOrderCtrl.text.trim()) ?? 0;
      var imageUrl = _imageUrl;
      if (_imageBytes != null) {
        imageUrl = await GroceryService.uploadStoreImage(_imageBytes!);
      }
      if (widget.isNew) {
        await GroceryService.createStore(
          name: _nameCtrl.text.trim(),
          location: _locationCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: imageUrl,
          operatingStatus: _open ? 'open' : 'closed',
          nextOpenTime: _nextOpenCtrl.text.trim(),
          deliveryAvailable: _deliveryAvailable,
          deliveryInfo: _deliveryInfoCtrl.text.trim(),
          expectedDeliveryWindow: _windowCtrl.text.trim(),
          serviceRadiusKm: radius,
          openingHours: _openingHoursCtrl.text.trim(),
          closingHours: _closingHoursCtrl.text.trim(),
          minimumOrderValue: minOrder,
          latitude: _lat,
          longitude: _lng,
        );
      } else {
        await GroceryService.updateStore(
          widget.store!.id,
          name: _nameCtrl.text.trim(),
          location: _locationCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: imageUrl,
          operatingStatus: _open ? 'open' : 'closed',
          nextOpenTime: _nextOpenCtrl.text.trim(),
          deliveryAvailable: _deliveryAvailable,
          deliveryInfo: _deliveryInfoCtrl.text.trim(),
          expectedDeliveryWindow: _windowCtrl.text.trim(),
          serviceRadiusKm: radius,
          openingHours: _openingHoursCtrl.text.trim(),
          closingHours: _closingHoursCtrl.text.trim(),
          minimumOrderValue: minOrder,
          latitude: _lat,
          longitude: _lng,
          gstin: _gstinCtrl.text.trim(),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('[GroceryStoreEdit] save failed: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      final tr2 = Provider.of<LanguageProvider>(context, listen: false).tr;
      final key = e is GroceryException ? GroceryService.errorKeyFor(e.code) : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
          content: Text(key != null && tr2(key).isNotEmpty ? tr2(key) : tr2('error_generic')),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(widget.isNew ? tr('od_add_store') : tr('od_edit_store')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _imageField(tr),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: tr('od_store_name'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? tr('od_field_required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: tr('od_store_location'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              if (_lat != null && _lng != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: LocationMapPreview(
                    latitude: _lat!,
                    longitude: _lng!,
                    height: 140,
                    onTap: _pickOnMap,
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _pickOnMap,
                icon: const Icon(Icons.pin_drop_outlined, size: 18),
                label: Text(
                  _lat == null ? tr('pick_on_map') : tr('change_location_on_map'),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  side: const BorderSide(color: Color(0xFF2563EB)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: tr('phone_number'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _gstinCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: tr('od_store_gstin'),
                  helperText: tr('od_store_gstin_hint'),
                  helperStyle: const TextStyle(fontSize: 11.5),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: tr('od_store_description'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: Theme.of(context).colorScheme.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _open,
                      onChanged: (v) => setState(() => _open = v),
                      title: Text(tr('od_store_open')),
                      subtitle: Text(_open ? tr('od_open_now') : tr('od_closed_now')),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TimePickerField(
                              label: tr('od_opening_time'),
                              value: _openingHoursCtrl.text,
                              onTap: () async {
                                final t = await _pickTime(context);
                                if (t != null) setState(() => _openingHoursCtrl.text = t);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _TimePickerField(
                              label: tr('od_closing_time'),
                              value: _closingHoursCtrl.text,
                              onTap: () async {
                                final t = await _pickTime(context);
                                if (t != null) setState(() => _closingHoursCtrl.text = t);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_open)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: TextFormField(
                          controller: _nextOpenCtrl,
                          decoration: InputDecoration(
                            labelText: tr('od_next_open_time'),
                            hintText: tr('od_next_open_hint'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    SwitchListTile(
                      value: _deliveryAvailable,
                      onChanged: (v) => setState(() => _deliveryAvailable = v),
                      title: Text(tr('od_delivery_available')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _deliveryInfoCtrl,
                decoration: InputDecoration(
                  labelText: tr('od_delivery_info'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _windowCtrl,
                decoration: InputDecoration(
                  labelText: tr('od_delivery_window'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _radiusCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: tr('od_service_radius_km'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return tr('od_field_required');
                  if (double.tryParse(v.trim()) == null) return tr('od_invalid_number');
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _minOrderCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: tr('od_min_order_value'),
                  prefixText: '\u20B9 ',
                  helperText: tr('od_min_order_hint'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return tr('od_field_required');
                  if (double.tryParse(v.trim()) == null) return tr('od_invalid_number');
                  return null;
                },
              ),
              const SizedBox(height: 20),
              if (!widget.isNew)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.radar, color: Color(0xFF2563EB)),
                    title: const Text('Delivery zones'),
                    subtitle: const Text(
                        'Extend coverage or set a different charge per area'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => GroceryDeliveryZonesScreen(
                            storeId: widget.store!.id),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: OneDistrictThreeDotLoader(color: Colors.white),
                        )
                      : Text(widget.isNew ? tr('od_create_store') : tr('save_changes'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageField(String Function(String) tr) {
    final hasImage = _imageBytes != null || _imageUrl.isNotEmpty;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('od_store_image'),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _saving ? null : _pickImage,
          child: Container(
            height: 160,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      _imageBytes != null
                          ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                          : Image.network(
                              _imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: scheme.surface,
                                child: const Icon(Icons.storefront, size: 48, color: Colors.grey),
                              ),
                            ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.white, size: 20),
                            tooltip: tr('od_remove_image'),
                            onPressed: _saving ? null : _removeImage,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.photo_library_outlined, size: 15, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(tr('od_change_image'),
                                  style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.add_photo_alternate_outlined, size: 42, color: Color(0xFF2563EB)),
                      const SizedBox(height: 8),
                      Text(tr('od_add_image'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF2563EB))),
                      const SizedBox(height: 3),
                      Text(tr('od_pick_image'),
                          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Future<String?> _pickTime(BuildContext context) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (t == null) return null;
    final hour = t.hour.toString().padLeft(2, '0');
    final minute = t.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _TimePickerField extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _TimePickerField({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.schedule, size: 20),
          suffixIcon: const Icon(Icons.arrow_drop_down, size: 20),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          value.isEmpty ? '--:--' : value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}