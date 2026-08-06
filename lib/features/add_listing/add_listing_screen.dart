import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../../core/services/image_compression_service.dart';
import '../../core/services/image_deduplication_service.dart';
import '../../core/cache/cache_service.dart';
import '../../core/constants/categories.dart';
import '../categories/category_picker_screen.dart';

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
  File? selectedImage;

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
    final image = await picker.pickImage(source: source);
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

    final compressedFile = await ImageCompressionService.compress(file);
    setState(() { selectedImage = compressedFile; });
  }

  Future<String?> uploadImage() async {
    if (selectedImage == null) return null;
    return ImageDeduplicationService.uploadImage(selectedImage!);
  }

  Future<void> submitListing() async {
    final category = isOtherCategory
        ? _sanitize(customCategoryController.text).trim()
        : selectedCategory;

    if (!_formKey.currentState!.validate()) return;

    if (category.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Provider.of<LanguageProvider>(context).tr('select_category'))),
      );
      return;
    }

    try {
      setState(() { loading = true; });

      final imageUrl = await uploadImage();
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
      });

      titleController.clear();
      descriptionController.clear();
      locationController.clear();
      phoneController.clear();
      priceController.clear();
      customCategoryController.clear();
      setState(() { selectedImage = null; selectedCategory = ''; isOtherCategory = false; });

      CacheService.invalidateByPrefix('category_');
      CacheService.invalidate('search_all');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Provider.of<LanguageProvider>(context).tr('listing_submitted_approval'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
        title: Text(tr('add_listing')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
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
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(icon: Icons.photo_outlined, title: Provider.of<LanguageProvider>(context).tr('listing_photo')),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: loading ? null : pickImage,
          child: Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              color: scheme.brightness == Brightness.dark
                  ? scheme.surfaceContainerHighest
                  : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: selectedImage == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        height: 56,
                        width: 56,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add_a_photo_outlined, color: Color(0xFF2563EB), size: 28),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        Provider.of<LanguageProvider>(context).tr('select_image'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Provider.of<LanguageProvider>(context).tr('photo_hint'),
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.file(selectedImage!, fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => setState(() { selectedImage = null; }),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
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
