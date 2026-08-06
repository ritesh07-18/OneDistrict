import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../../core/utils/image_utils.dart';
import '../../core/services/image_deduplication_service.dart';
import '../../core/cache/cache_service.dart';
import '../../core/constants/categories.dart';
import '../categories/category_picker_screen.dart';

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
  File? selectedImage;
  String? _oldImageUrl;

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
    _oldImageUrl = widget.listing['image_url'];
  }

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (image == null) return;

    final file = File(image.path);
    final sizeKb = file.lengthSync() / 1024;
    if (sizeKb > 5120) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Provider.of<LanguageProvider>(context).tr('image_too_large'))),
        );
      }
      return;
    }
    final ext = image.path.split('.').last.toLowerCase();
    if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Provider.of<LanguageProvider>(context).tr('invalid_image_format'))),
        );
      }
      return;
    }

    setState(() { selectedImage = file; });
  }

  Future<void> _deleteOldImage() async {
    if (_oldImageUrl == null || _oldImageUrl!.isEmpty) return;
    try {
      final parts = _oldImageUrl!.split('/');
      final fileName = parts.last;
      if (fileName.isNotEmpty) {
        await Supabase.instance.client.storage.from('listings').remove([fileName]);
      }
    } catch (_) {}
  }

  Future<String?> uploadImage() async {
    if (selectedImage == null) return widget.listing['image_url'];

    try {
      final newUrl = await ImageDeduplicationService.uploadImage(selectedImage!);
      if (newUrl != null && _oldImageUrl != null && _oldImageUrl != newUrl) {
        await _deleteOldImage();
      }
      return newUrl ?? widget.listing['image_url'];
    } catch (e) {
      return widget.listing['image_url'];
    }
  }

  Future<void> updateListing() async {
    try {
      setState(() { loading = true; });
      final imageUrl = await uploadImage();
      final category = isOtherCategory
          ? customCategoryController.text.trim()
          : selectedCategory;
      if (category.isEmpty) {
        if (mounted) {
          setState(() { loading = false; });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(Provider.of<LanguageProvider>(context).tr('select_category'))),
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
      }).eq('id', widget.listing['id']);

      CacheService.invalidateByPrefix('category_');
      CacheService.invalidate('search_all');
      CacheService.invalidateAll();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Provider.of<LanguageProvider>(context).tr('listing_updated'))),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${Provider.of<LanguageProvider>(context).tr('failed_to_update')}: $e')));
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
            GestureDetector(
              onTap: pickImage,
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: selectedImage != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(selectedImage!, fit: BoxFit.cover),
                      )
                    : widget.listing['image_url'] != null && widget.listing['image_url'].toString().isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: thumbnailUrl(widget.listing['image_url']),
                              fit: BoxFit.cover,
                              placeholder: (context, _) => const Center(child: CircularProgressIndicator()),
                              errorWidget: (context, _, _) => const Center(child: Icon(Icons.image)),
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.add_a_photo, size: 40),
                              const SizedBox(height: 8),
                              Text(tr('tap_change_image')),
                            ],
                          ),
              ),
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
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(tr('update_listing')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
