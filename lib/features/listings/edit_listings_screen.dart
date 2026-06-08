import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
class EditListingScreen extends StatefulWidget {
  final Map<String, dynamic> listing;

  const EditListingScreen({
    super.key,
    required this.listing,
  });

  @override
  State<EditListingScreen> createState() =>
      _EditListingScreenState();
}

class _EditListingScreenState
    extends State<EditListingScreen> {
  late TextEditingController titleController;
  late TextEditingController descriptionController;
  late TextEditingController locationController;
  late TextEditingController phoneController;
  late TextEditingController priceController;

  bool loading = false;
String selectedDistrict = 'Balrampur';
  File? selectedImage;

  @override
  void initState() {
    super.initState();

    titleController = TextEditingController(
      text: widget.listing['title'] ?? '',
    );

    descriptionController =
        TextEditingController(
      text:
          widget.listing['description'] ??
              '',
    );

    locationController =
        TextEditingController(
      text: widget.listing['location'] ??
          '',
    );

    phoneController = TextEditingController(
      text: widget.listing['phone'] ?? '',
    );

    priceController = TextEditingController(
      text: widget.listing['price']
              ?.toString() ??
          '',
    );
    selectedDistrict =
    widget.listing['district'] ??
        'Balrampur';
  }
  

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
  if (selectedImage == null) {
    return widget.listing['image_url'];
  }

  try {
    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${path.basename(selectedImage!.path)}';

    await Supabase.instance.client.storage
        .from('listings')
        .upload(
          fileName,
          selectedImage!,
        );

    return Supabase.instance.client.storage
        .from('listings')
        .getPublicUrl(fileName);
  } catch (e) {
    debugPrint(e.toString());
    return widget.listing['image_url'];
  }
}
  Future<void> updateListing() async {
    try {
      setState(() {
        loading = true;
      });
final imageUrl = await uploadImage();
      await Supabase.instance.client
          .from('listings')
          .update({
        'title':
            titleController.text.trim(),
        'description':
            descriptionController.text
                .trim(),
        'location':
            locationController.text
                .trim(),
        'phone':
            phoneController.text.trim(),
        'price':
            priceController.text.trim(),
            'image_url':
    imageUrl,
      })
          .eq(
        'id',
        widget.listing['id'],
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          SnackBar(
            content:
                Text(e.toString()),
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
      appBar: AppBar(
        title:
            const Text('Edit Listing'),
        backgroundColor:
            const Color(0xFF0A2E8A),
        foregroundColor:
            Colors.white,
      ),
      body: SingleChildScrollView(
        padding:
            const EdgeInsets.all(16),
        child: Column(
          children: [
            GestureDetector(
  onTap: pickImage,
  child: Container(
    height: 200,
    width: double.infinity,
    decoration: BoxDecoration(
      borderRadius:
          BorderRadius.circular(12),
      border: Border.all(
        color: Colors.grey,
      ),
    ),
    child: selectedImage != null
        ? ClipRRect(
            borderRadius:
                BorderRadius.circular(
                    12),
            child: Image.file(
              selectedImage!,
              fit: BoxFit.cover,
            ),
          )
        : widget.listing['image_url'] !=
                    null &&
                widget.listing[
                        'image_url']
                    .toString()
                    .isNotEmpty
            ? ClipRRect(
                borderRadius:
                    BorderRadius.circular(
                        12),
                child: Image.network(
                  widget.listing[
                      'image_url'],
                  fit: BoxFit.cover,
                ),
              )
            : const Center(
                child: Icon(
                  Icons.add_a_photo,
                  size: 50,
                ),
              ),
  ),
),

const SizedBox(height: 16),
            TextField(
              controller:
                  titleController,
              decoration:
                  const InputDecoration(
                labelText: 'Title',
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller:
                  descriptionController,
              maxLines: 3,
              decoration:
                  const InputDecoration(
                labelText:
                    'Description',
              ),
            ),

            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
  value: selectedDistrict,
  decoration: const InputDecoration(
    labelText: 'City',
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

const SizedBox(height: 12),

            TextField(
              controller:
                  locationController,
              decoration:
                  const InputDecoration(
                labelText:
                    'Location',
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller:
                  phoneController,
              decoration:
                  const InputDecoration(
                labelText: 'Phone',
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller:
                  priceController,
              keyboardType:
                  TextInputType.number,
              decoration:
                  const InputDecoration(
                labelText: 'Price',
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              width:
                  double.infinity,
              height: 50,
              child:
                  ElevatedButton(
                onPressed: loading
                    ? null
                    : updateListing,
                child: loading
                    ? const CircularProgressIndicator()
                    : const Text(
                        'Update Listing',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}