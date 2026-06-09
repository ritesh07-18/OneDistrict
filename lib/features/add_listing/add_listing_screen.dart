import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import '../../language_provider.dart';
class AddListingScreen extends StatefulWidget {
  const AddListingScreen({super.key});

  @override
  State<AddListingScreen> createState() => _AddListingScreenState();
}

class _AddListingScreenState extends State<AddListingScreen> {
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final locationController = TextEditingController();
  final phoneController = TextEditingController();
final priceController = TextEditingController();

  String selectedType = 'Property';
  String selectedDistrict = 'Balrampur';
  bool loading = false;
  File? selectedImage;
Future<void> pickImage() async {
  final picker = ImagePicker();

  final image = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 80,
  );

  if (image == null) return;

  setState(() {
    selectedImage = File(image.path);
  });
}
Future<String?> uploadImage() async {
  if (selectedImage == null) return null;

  try {
    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${path.basename(selectedImage!.path)}';

    await Supabase.instance.client.storage
        .from('listings')
        .upload(
          fileName,
          selectedImage!,
        );

    final imageUrl = Supabase
        .instance.client.storage
        .from('listings')
        .getPublicUrl(fileName);

    return imageUrl;
  } catch (e) {
    debugPrint(e.toString());
    return null;
  }
}
  Future<void> submitListing() async {
    try {
      print('TITLE: ${titleController.text}');
print('LOCATION: ${locationController.text}');
print('PHONE: ${phoneController.text}');
     if (titleController.text.trim().isEmpty ||
    locationController.text.trim().isEmpty ||
    phoneController.text.trim().isEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'Title, Location and Phone are required',
      ),
    ),
  );
  return;
}



if (!RegExp(r'^[0-9]{10}$')
    .hasMatch(phoneController.text.trim())) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'Enter a valid 10-digit phone number',
      ),
    ),
  );
  return;
}


      setState(() {
        loading = true;
      });
final imageUrl = await uploadImage();
      await Supabase.instance.client
          .from('listings')
          .insert({
        'user_id':
            Supabase.instance.client.auth.currentUser!.id,
        'type': selectedType,
        'district': selectedDistrict,
        'title': titleController.text.trim(),
        'description':
            descriptionController.text.trim(),
        'location':
    locationController.text.trim(),

'phone':
    phoneController.text.trim(),

'price':
    priceController.text.trim(),
    'image_url': 
    imageUrl,

'status': 'pending',
      });

      titleController.clear();
      descriptionController.clear();
      locationController.clear();
      phoneController.clear();
      priceController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Listing submitted for approval',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
   titleController.dispose();
descriptionController.dispose();
locationController.dispose();
phoneController.dispose();
priceController.dispose();
super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('add_listing'),
),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            GestureDetector(
  onTap: pickImage,
  child: Container(
    height: 180,
    width: double.infinity,
    decoration: BoxDecoration(
      border: Border.all(
        color: Colors.grey.shade400,
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: selectedImage == null
        ?  Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_a_photo,
                size: 40,
              ),
              SizedBox(height: 8),
              Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('select_image'),
),
            ],
          )
        : ClipRRect(
            borderRadius:
                BorderRadius.circular(12),
            child: Image.file(
              selectedImage!,
              fit: BoxFit.cover,
            ),
          ),
  ),
),

const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedType,
              decoration:  InputDecoration(
                labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('listing_type'),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Property',
                  child: Text('Property'),
                ),
                DropdownMenuItem(
                  value: 'Business',
                  child: Text('Business'),
                ),
                DropdownMenuItem(
                  value: 'Vehicle',
                  child: Text('Vehicle'),
                ),
                DropdownMenuItem(
                  value: 'Service',
                  child: Text('Service'),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  selectedType = value!;
                });
              },
            ),
            const SizedBox(height: 12),

DropdownButtonFormField<String>(
  value: selectedDistrict,
  decoration:  InputDecoration(
    labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('city'),
    border: OutlineInputBorder(),
  ),
  items: const [
    DropdownMenuItem(
      value: 'Balrampur',
      child: Text('Balrampur'),
    ),
    DropdownMenuItem(
      value: 'Tulsipur',
      child: Text('Tulsipur'),
    ),
    DropdownMenuItem(
      value: 'Utraula',
      child: Text('Utraula'),
    ),
    DropdownMenuItem(
      value: 'Pachperwa',
      child: Text('Pachperwa'),
    ),
  ],
  onChanged: (value) {
    setState(() {
      selectedDistrict = value!;
    });
  },
),
            const SizedBox(height: 16),

            TextField(
              controller: titleController,
              decoration:  InputDecoration(
                labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('title'),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

TextField(
  controller: priceController,
  keyboardType: TextInputType.number,
  decoration:  InputDecoration(
  labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('price'),
    border: OutlineInputBorder(),
  ),
),

            const SizedBox(height: 16),

            TextField(
              controller: descriptionController,
              maxLines: 3,
              decoration:  InputDecoration(
                labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('description'),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: locationController,
              decoration:  InputDecoration(
                labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('location'),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration:  InputDecoration(
                labelText:
    Provider.of<LanguageProvider>(
      context,
    ).tr('phone_number'),
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone),
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: loading ? null : submitListing,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2E8A),
                  foregroundColor: Colors.white,
                ),
                child: loading
                    ? const CircularProgressIndicator(
                        color: Colors.white,
                      )
                    : Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('submit_listing'),
),
                      ),
              ),
            
          ],
        ),
      ),
    );
  }
}