import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/services/image_compression_service.dart';
import 'package:onedistrict/core/services/image_deduplication_service.dart';
import 'package:onedistrict/core/cache/cache_service.dart';
import 'package:onedistrict/core/constants/categories.dart';
import 'package:onedistrict/features/categories/screens/category_picker_screen.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/services/google_geocoding_service.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';

String _sanitize(String input) {
  return input.trim().replaceAll(RegExp(r'[<>&"()]'), '').replaceAll("'", '');
}

class AddListingScreen extends StatefulWidget {
  const AddListingScreen({super.key});

  @override
  State<AddListingScreen> createState() => _AddListingScreenState();
}

class _AddListingScreenState extends State<AddListingScreen> {
  final _formKey = GlobalKey<FormState>();

  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final locationController = TextEditingController();
  final phoneController = TextEditingController();
  final priceController = TextEditingController();
  final customCategoryController = TextEditingController();

  String selectedCategory = '';
  bool isOtherCategory = false;
  String selectedDistrict = 'Balrampur';
  bool loading = false;
  List<Uint8List> selectedImages = [];
  double? _pickedLat;
  double? _pickedLng;
  String? _pickedAddress;
  static const int _maxImages = 3;

  Future<void> pickCategory() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CategoryPickerScreen(selected: selectedCategory)),
    );
    if (result == null) return;
    setState(() {
      selectedCategory = result == 'Other' ? 'Other' : result;
      isOtherCategory = result == 'Other';
      if (!isOtherCategory) customCategoryController.clear();
    });
  }

  Future<void> pickLocationOnMap() async {
    final initial = (_pickedLat != null && _pickedLng != null)
        ? LatLng(_pickedLat!, _pickedLng!)
        : MapConstants.centerForCity(selectedDistrict);
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialCenter: initial,
          initialAddress: _pickedAddress,
        ),
      ),
    );
    if (result == null) return;
    setState(() {
      _pickedLat = result.latitude;
      _pickedLng = result.longitude;
      _pickedAddress = result.address;
      if (locationController.text.trim().isEmpty && result.address.isNotEmpty) {
        locationController.text = result.address;
      }
    });
  }

  Future<void> pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 4,
                width: 36,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ImageOption(
                    icon: Icons.photo_library_outlined,
                    label: Provider.of<LanguageProvider>(context).tr('gallery'),
                    onTap: () => Navigator.pop(context, ImageSource.gallery),
                  ),
                  _ImageOption(
                    icon: Icons.photo_camera_outlined,
                    label: Provider.of<LanguageProvider>(context).tr('camera'),
                    onTap: () => Navigator.pop(context, ImageSource.camera),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 70,
    );
    if (image == null) return;

    final bytes = await image.readAsBytes();
    final sizeKb = bytes.length / 1024;
    if (sizeKb > 5120) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('image_too_large'))),
        );
      }
      return;
    }
    final ext = (image.name.isEmpty
            ? image.path
            : image.name)
        .split('.')
        .last
        .toLowerCase();
    if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('invalid_image_format'))),
        );
      }
      return;
    }

    final compressed = await ImageCompressionService.compressBytes(bytes);
    if (selectedImages.length >= _maxImages) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).trWith('max_images_reached', {'count': '$_maxImages'}))),
        );
      }
      return;
    }
    setState(() { selectedImages = [...selectedImages, compressed]; });
  }

  Future<String?> uploadImage() async {
    if (selectedImages.isEmpty) return null;
    final urls = <String>[];
    for (final img in selectedImages) {
      final url = await ImageDeduplicationService.uploadImage(img);
      if (url != null && url.isNotEmpty) urls.add(url);
    }
    return urls.join(',');
  }

  Future<void> submitListing() async {
    final category = isOtherCategory
        ? _sanitize(customCategoryController.text).trim()
        : selectedCategory;

    if (!_formKey.currentState!.validate()) return;

    if (category.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('select_category'))),
      );
      return;
    }

    try {
      setState(() { loading = true; });

      final imageUrl = await uploadImage();

      // Identify the actual location when the seller didn't drop a pin:
      // geocode the typed address (biased to the chosen city) so the listing
      // gets real coordinates and buyers can open directions to it.
      var latitude = _pickedLat;
      var longitude = _pickedLng;
      var address = _pickedAddress;
      if (latitude == null || longitude == null) {
        final query = [
          _sanitize(locationController.text).trim(),
          selectedDistrict,
        ].where((s) => s.isNotEmpty).join(', ');
        final resolved = await GoogleGeocodingService.resolve(
          query,
          proximity: MapConstants.centerForCity(selectedDistrict),
        );
        if (resolved != null) {
          latitude = resolved.point.latitude;
          longitude = resolved.point.longitude;
          address ??= resolved.placeName;
        }
      }

      await Supabase.instance.client.from('listings').insert({
        'user_id': Supabase.instance.client.auth.currentUser!.id,
        'type': categoryToType(category),
        'category': category,
        'district': selectedDistrict,
        'title': _sanitize(titleController.text),
        'description': _sanitize(descriptionController.text),
        'location': _sanitize(locationController.text),
        'phone': _sanitize(phoneController.text),
        'price': _sanitize(priceController.text),
        'image_url': imageUrl,
        'status': 'pending',
        if (latitude != null && longitude != null) 'latitude': latitude,
        if (latitude != null && longitude != null) 'longitude': longitude,
        if (latitude != null && longitude != null) 'address': address,
      });

      titleController.clear();
      descriptionController.clear();
      locationController.clear();
      phoneController.clear();
      priceController.clear();
      customCategoryController.clear();
      setState(() {
        selectedImages = [];
        selectedCategory = '';
        isOtherCategory = false;
        _pickedLat = null;
        _pickedLng = null;
        _pickedAddress = null;
      });

      CacheService.invalidateByPrefix('category_');
      CacheService.invalidate('search_all');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('listing_submitted_approval'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    locationController.dispose();
    phoneController.dispose();
    priceController.dispose();
    customCategoryController.dispose();
    super.dispose();
  }

  String Function(String, Map<String, String>) get trWith =>
      Provider.of<LanguageProvider>(context).trWith;

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('add_listing')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: ResponsiveContent(
            maxWidth: 700,
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPhotoSection(context),
              const SizedBox(height: 24),
              _SectionHeader(icon: Icons.category_outlined, title: tr('category')),
              const SizedBox(height: 12),
              _buildCategoryField(context),
              if (isOtherCategory) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: customCategoryController,
                  decoration: _decoration(
                    context,
                    label: tr('type_category'),
                    hint: tr('type_category_hint'),
                    icon: Icons.edit_outlined,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedDistrict,
                decoration: _decoration(
                  context,
                  label: tr('city'),
                  icon: Icons.location_city_outlined,
                ),
                items: const [
                  DropdownMenuItem(value: 'Balrampur', child: Text('Balrampur')),
                  DropdownMenuItem(value: 'Tulsipur', child: Text('Tulsipur')),
                  DropdownMenuItem(value: 'Utraula', child: Text('Utraula')),
                  DropdownMenuItem(value: 'Pachperwa', child: Text('Pachperwa')),
                ],
                onChanged: (value) { setState(() { selectedDistrict = value!; }); },
              ),
              const SizedBox(height: 24),
              _SectionHeader(icon: Icons.description_outlined, title: tr('what_are_you_listing')),
              const SizedBox(height: 12),
              TextFormField(
                controller: titleController,
                maxLength: 80,
                decoration: _decoration(
                  context,
                  label: '${tr('title')} *',
                  hint: tr('title_hint'),
                  icon: Icons.title_outlined,
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? tr('title_required') : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: _decoration(
                  context,
                  label: tr('price'),
                  hint: tr('price_hint'),
                  icon: Icons.currency_rupee,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: descriptionController,
                maxLines: 4,
                decoration: _decoration(
                  context,
                  label: tr('description'),
                  hint: tr('description_hint'),
                  icon: Icons.notes_outlined,
                ),
              ),
              const SizedBox(height: 24),
              _SectionHeader(icon: Icons.contact_phone_outlined, title: tr('contact_details')),
              const SizedBox(height: 12),
              TextFormField(
                controller: locationController,
                decoration: _decoration(
                  context,
                  label: '${tr('location')} *',
                  hint: tr('location_hint'),
                  icon: Icons.place_outlined,
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? tr('location_required') : null,
              ),
              const SizedBox(height: 12),
              _buildMapPicker(context),
              const SizedBox(height: 16),
              TextFormField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: _decoration(
                  context,
                  label: '${tr('phone_number')} *',
                  hint: tr('phone_hint'),
                  icon: Icons.phone_outlined,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return tr('phone_required');
                  if (!RegExp(r'^[0-9]{10}$').hasMatch(v.trim())) {
                    return tr('phone_invalid');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: loading ? null : submitListing,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF93C5FD),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 2,
                  ),
                  child: loading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: OneDistrictThreeDotLoader(color: Colors.white),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_outline, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              tr('submit_listing'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  tr('goes_live_after_approval'),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildMapPicker(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final hasPin = _pickedLat != null && _pickedLng != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasPin) ...[
          LocationMapPreview(
            latitude: _pickedLat!,
            longitude: _pickedLng!,
            height: 160,
            onTap: loading ? null : pickLocationOnMap,
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton.icon(
            onPressed: loading ? null : pickLocationOnMap,
            icon: const Icon(Icons.add_location_alt_outlined, size: 20),
            label: Text(hasPin ? tr('change_location_on_map') : tr('pick_on_map')),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF2563EB),
              side: const BorderSide(color: Color(0xFF2563EB)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(icon: Icons.photo_outlined, title: tr('listing_photo')),
        const SizedBox(height: 4),
        Text(
          trWith('max_images_hint', {'count': '$_maxImages'}),
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            ...selectedImages.asMap().entries.map((entry) {
              final index = entry.key;
              final img = entry.value;
              return Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(img, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        selectedImages = [...selectedImages]..removeAt(index);
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, color: Colors.white, size: 14),
                      ),
                    ),
                  ),
                ],
              );
            }),
            if (selectedImages.length < _maxImages)
              GestureDetector(
                onTap: loading ? null : pickImage,
                child: Container(
                  decoration: BoxDecoration(
                    color: scheme.brightness == Brightness.dark
                        ? scheme.surfaceContainerHighest
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        height: 40,
                        width: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add_a_photo_outlined, color: Color(0xFF2563EB), size: 20),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr('add_photo'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (selectedImages.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            tr('select_image'),
            style: const TextStyle(fontSize: 13, color: Colors.grey),
          ),
        ],
      ],
    );
  }

  Widget _buildCategoryField(BuildContext context) {
    final item = selectedCategory.isEmpty
        ? null
        : categoryItemByName(selectedCategory == 'Other' ? 'Other' : selectedCategory);
    return InkWell(
      onTap: loading ? null : pickCategory,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: _decoration(
          context,
          label: '${Provider.of<LanguageProvider>(context).tr('category')} *',
          icon: item?.icon ?? Icons.category_outlined,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                selectedCategory.isEmpty ? Provider.of<LanguageProvider>(context).tr('select_category_field') : selectedCategory,
                style: TextStyle(
                  fontSize: 15,
                  color: selectedCategory.isEmpty
                      ? Colors.grey
                      : Theme.of(context).colorScheme.onSurface,
                  fontWeight: selectedCategory.isEmpty
                      ? FontWeight.normal
                      : FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoration(
    BuildContext context, {
    required String label,
    String? hint,
    IconData? icon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, color: const Color(0xFF2563EB)),
      counterText: '',
      filled: true,
      fillColor: scheme.brightness == Brightness.dark
          ? scheme.surfaceContainerHighest
          : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.6),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 28,
          width: 28,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: const Color(0xFF2563EB)),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _ImageOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ImageOption({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: const Color(0xFF2563EB), size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
