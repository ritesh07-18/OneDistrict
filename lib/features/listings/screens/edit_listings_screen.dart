import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/services/image_deduplication_service.dart';
import 'package:onedistrict/core/services/image_compression_service.dart';
import 'package:onedistrict/core/cache/cache_service.dart';
import 'package:onedistrict/core/constants/categories.dart';
import 'package:onedistrict/features/categories/screens/category_picker_screen.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';

class EditListingScreen extends StatefulWidget {
  final Map<String, dynamic> listing;

  const EditListingScreen({super.key, required this.listing});

  @override
  State<EditListingScreen> createState() => _EditListingScreenState();
}

class _EditListingScreenState extends State<EditListingScreen> {
  late TextEditingController titleController;
  late TextEditingController descriptionController;
  late TextEditingController locationController;
  late TextEditingController phoneController;
  late TextEditingController priceController;
  late TextEditingController customCategoryController;

  bool loading = false;
  String selectedCategory = '';
  bool isOtherCategory = false;
  String selectedDistrict = 'Balrampur';
  List<String> _existingImages = [];
  List<Uint8List> _newImages = [];
  double? _pickedLat;
  double? _pickedLng;
  String? _pickedAddress;
  static const int _maxImages = 3;

  static const _districts = ['Balrampur', 'Tulsipur', 'Utraula', 'Pachperwa'];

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

  @override
  void initState() {
    super.initState();
    titleController = TextEditingController(text: widget.listing['title'] ?? '');
    descriptionController = TextEditingController(text: widget.listing['description'] ?? '');
    locationController = TextEditingController(text: widget.listing['location'] ?? '');
    phoneController = TextEditingController(text: widget.listing['phone'] ?? '');
    priceController = TextEditingController(text: widget.listing['price']?.toString() ?? '');
    customCategoryController = TextEditingController();
    final category = widget.listing['category']?.toString() ?? '';
    if (category.isNotEmpty && allCategories.any((c) => c.name == category)) {
      selectedCategory = category;
    } else if (category.isNotEmpty) {
      isOtherCategory = true;
      selectedCategory = 'Other';
      customCategoryController.text = category;
    } else {
      final type = widget.listing['type']?.toString() ?? '';
      final match = allCategories
          .where((c) => c.type == type && (c.name == 'Properties' || c.name == 'Vehicles' || c.name == 'Business'))
          .toList();
      selectedCategory = match.isNotEmpty ? match.first.name : '';
    }
    final district = widget.listing['district']?.toString() ?? '';
    selectedDistrict = _districts.contains(district) ? district : 'Balrampur';
    _existingImages = parseImageUrls(widget.listing['image_url']);
    _pickedLat = (widget.listing['latitude'] as num?)?.toDouble();
    _pickedLng = (widget.listing['longitude'] as num?)?.toDouble();
    // Bad legacy pins outside Balrampur district are dropped so the edit
    // screen never re-saves or re-displays them.
    if (!MapConstants.withinDistrict(_pickedLat, _pickedLng)) {
      _pickedLat = null;
      _pickedLng = null;
    }
    _pickedAddress = widget.listing['address']?.toString();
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
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 80,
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
    final ext = (image.name.isEmpty ? image.path : image.name)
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

    if (_existingImages.length + _newImages.length >= _maxImages) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).trWith('max_images_reached', {'count': '$_maxImages'}))),
        );
      }
      return;
    }
    final compressed = await ImageCompressionService.compressBytes(bytes);
    setState(() { _newImages = [..._newImages, compressed]; });
  }

  void _openFullImage(String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: const Text(''),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) => InteractiveViewer(
              maxScale: 6,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth,
                  maxHeight: constraints.maxHeight,
                ),
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  placeholder: (context, _) => Center(
                    child: OneDistrictThreeDotLoader(color: Colors.white),
                  ),
                  errorWidget: (context, _, _) => const Center(
                    child: Icon(Icons.broken_image, color: Colors.white54, size: 48),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<String?> uploadImages() async {
    // Upload any newly added local files.
    final newUrls = <String>[];
    for (final img in _newImages) {
      try {
        final url = await ImageDeduplicationService.uploadImage(img);
        if (url != null && url.isNotEmpty) newUrls.add(url);
      } catch (_) {}
    }
    return [..._existingImages, ...newUrls].join(',');
  }

  Future<void> _deleteRemovedImages() async {
    await _deleteFiles(_removedExisting);
  }

  Future<void> _deleteFiles(List<String> urls) async {
    if (urls.isEmpty) return;
    try {
      final files = urls
          .map((u) => u.split('/').last)
          .where((f) => f.isNotEmpty)
          .toList();
      if (files.isNotEmpty) {
        await Supabase.instance.client.storage.from('listings').remove(files);
      }
    } catch (_) {}
  }

  List<String> get _removedExisting {
    // The list of URLs that existed originally but are no longer in
    // _existingImages (i.e. the user removed them).
    final original = parseImageUrls(widget.listing['image_url']);
    return original.where((u) => !_existingImages.contains(u)).toList();
  }

  Future<void> updateListing() async {
    try {
      setState(() { loading = true; });
      final imageUrl = await uploadImages();
      final category = isOtherCategory
          ? customCategoryController.text.trim()
          : selectedCategory;
      if (category.isEmpty) {
        if (mounted) {
          setState(() { loading = false; });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('select_category'))),
          );
        }
        return;
      }
      await Supabase.instance.client.from('listings').update({
        'type': categoryToType(category),
        'category': category,
        'district': selectedDistrict,
        'title': titleController.text.trim(),
        'description': descriptionController.text.trim(),
        'location': locationController.text.trim(),
        'phone': phoneController.text.trim(),
        'price': priceController.text.trim(),
        'image_url': imageUrl,
        if (_pickedLat != null && _pickedLng != null) 'latitude': _pickedLat,
        if (_pickedLat != null && _pickedLng != null) 'longitude': _pickedLng,
        if (_pickedLat != null && _pickedLng != null) 'address': _pickedAddress,
      }).eq('id', widget.listing['id']);

      // Clean up any images the user removed from storage.
      await _deleteRemovedImages();

      CacheService.invalidateByPrefix('category_');
      CacheService.invalidate('search_all');
      CacheService.invalidateAll();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('listing_updated'))),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context).tr('failed_to_update'))));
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

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('edit_listing')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                ..._existingImages.asMap().entries.map((entry) {
                  final index = entry.key;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: GestureDetector(
                          onTap: () => _openFullImage(_existingImages[index]),
                          child: ListingNetworkImage(
                            imageUrl: _existingImages[index],
                            fit: BoxFit.cover,
                            placeholderIcon: Icons.image,
                            errorIcon: Icons.image,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _existingImages = [..._existingImages]..removeAt(index);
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
                ..._newImages.asMap().entries.map((entry) {
                  final index = entry.key;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(_newImages[index], fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _newImages = [..._newImages]..removeAt(index);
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
                if (_existingImages.length + _newImages.length < _maxImages)
                  GestureDetector(
                    onTap: loading ? null : pickImage,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_a_photo, size: 32),
                          const SizedBox(height: 6),
                          Text(tr('add_photo'), style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              trWith('max_images_hint', {'count': '$_maxImages'}),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: loading ? null : pickCategory,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: tr('category'),
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.arrow_drop_down),
                ),
                child: Text(
                  selectedCategory.isEmpty
                      ? tr('select_category_field')
                      : selectedCategory,
                  style: TextStyle(
                    fontSize: 16,
                    color: selectedCategory.isEmpty ? Colors.grey : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
            if (isOtherCategory) ...[
              const SizedBox(height: 12),
              TextField(
                controller: customCategoryController,
                decoration: InputDecoration(
                  labelText: tr('type_category'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedDistrict,
              decoration: InputDecoration(
                labelText: tr('city'),
                border: const OutlineInputBorder(),
              ),
              items: _districts
                  .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                  .toList(),
              onChanged: (value) { setState(() { selectedDistrict = value!; }); },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              decoration: InputDecoration(labelText: tr('title'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('price'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descriptionController,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('description'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: locationController,
              decoration: InputDecoration(labelText: tr('location'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            _buildMapPicker(context),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: tr('phone'),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.phone),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: loading ? null : updateListing,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
                child: loading
                    ? const OneDistrictThreeDotLoader(color: Colors.white)
                    : Text(tr('update_listing')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
