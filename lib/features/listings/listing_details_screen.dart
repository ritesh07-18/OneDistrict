import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class ListingDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> listing;

  const ListingDetailsScreen({
    super.key,
    required this.listing,
  });

  @override
  State<ListingDetailsScreen> createState() =>
      _ListingDetailsScreenState();
}

class _ListingDetailsScreenState
    extends State<ListingDetailsScreen> {
  @override
  void initState() {
    super.initState();
    incrementViews();
  }

  Future<void> incrementViews() async {
  try {
    final currentListing =
        await Supabase.instance.client
            .from('listings')
            .select('views')
            .eq(
              'id',
              widget.listing['id'],
            )
            .single();

    final currentViews =
        currentListing['views'] ?? 0;

    await Supabase.instance.client
        .from('listings')
        .update({
      'views': currentViews + 1,
    })
    
        .eq(
      'id',
      widget.listing['id'],
    );
  } 
  catch (e) {
    debugPrint(
      'VIEW ERROR: $e',
    );
  }
  
}

  Future<void> makeCall(String phone) async {
    final Uri uri = Uri(
      scheme: 'tel',
      path: phone,
    );

    await launchUrl(uri);
  }

  Future<void> openWhatsApp(String phone) async {
    final Uri uri = Uri.parse(
      'https://wa.me/$phone',
    );

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone =
        widget.listing['phone'] ?? '';

    return Scaffold(
      backgroundColor: const Color(
        0xFFF5F7FA,
      ),
      appBar: AppBar(
        title: Text(
          widget.listing['title'] ??
              'Listing',
        ),
        
        backgroundColor:
            const Color(0xFF0A2E8A),
        foregroundColor:
            Colors.white,
      ),
      body: SingleChildScrollView(
        padding:
            const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            if (widget.listing[
                        'image_url'] !=
                    null &&
                widget.listing[
                        'image_url']
                    .toString()
                    .isNotEmpty)
           ClipRRect(
  borderRadius:
      BorderRadius.circular(16),
  child: SizedBox(
    height: 300,
    width: double.infinity,
    child: InteractiveViewer(
      minScale: 1,
      maxScale: 4,
      child: Image.network(
        widget.listing['image_url'],
        fit: BoxFit.contain,
      ),
    ),
  ),
),

            const SizedBox(height: 20),

            Text(
              widget.listing['title'] ??
                  '',
              style:
                  const TextStyle(
                fontSize: 26,
                fontWeight:
                    FontWeight.bold,
              ),
            ),

            const SizedBox(height: 20),

            Card(
              child: Padding(
                padding:
                    const EdgeInsets.all(
                        16),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                  children: [
                   Row(
  children: [
    const Icon(
      Icons.category,
      color: Color(0xFF0A2E8A),
    ),
    const SizedBox(width: 8),
    Text(
      widget.listing['type'] ?? '',
    ),
  ],
),

const SizedBox(height: 12),

Row(
  children: [
    const Icon(
      Icons.location_on,
      color:const Color(0xFF0A2E8A)
    ),
    const SizedBox(width: 8),
    Expanded(
      child: Text(
        widget.listing['location'] ?? '',
      ),
    ),
  ],
),

const SizedBox(height: 12),

Row(
  children: [
    const Icon(
      Icons.location_city,
      color: Color(0xFF0A2E8A),
    ),
    const SizedBox(width: 8),
    Text(
      widget.listing['district'] ?? 'N/A',
    ),
  ],
),

const SizedBox(height: 12),

Row(
  children: [
    const Icon(
      Icons.phone,
      color: Colors.green,
    ),
    const SizedBox(width: 8),
    Text(phone),
  ],
),

const SizedBox(height: 12),

Row(
  children: [
    const Icon(
      Icons.visibility,
      color: Colors.deepPurple,
    ),
    const SizedBox(width: 8),
    Text(
      '${widget.listing['views'] ?? 0} views',
    ),
  ],
),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

           Container(
  padding: const EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 10,
  ),
  decoration: BoxDecoration(
    color: const Color(0xFF0A2E8A),
    borderRadius:
        BorderRadius.circular(12),
  ),
  child: Text(
  widget.listing['price']
              ?.toString()
              .trim()
              .isNotEmpty ==
          true
      ? '₹${widget.listing['price']}'
      : 'Contact for Pricing',
  style: const TextStyle(
    fontSize: 24,
    color: Colors.white,
    fontWeight: FontWeight.bold,
  ),
),
),

            const SizedBox(height: 20),
Card(
  child: Padding(
    padding:
        const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        const Text(
          'Description',
          style: TextStyle(
            fontSize: 20,
            fontWeight:
                FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.listing[
                  'description'] ??
              'No description',
        ),
      ],
    ),
  ),
),

const SizedBox(height: 20),
          

            const SizedBox(height: 30),

            SizedBox(
              width:
                  double.infinity,
              height: 50,
              child:
                  ElevatedButton.icon(
                onPressed: () {
                  makeCall(phone);
                },
                icon: const Icon(
                    Icons.call),
                label: const Text(
                    'Call Now'),
                style:
                    ElevatedButton
                        .styleFrom(
                  backgroundColor:
                      Colors.green,
                  foregroundColor:
                      Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width:
                  double.infinity,
              height: 50,
              child:
                  ElevatedButton.icon(
                onPressed: () {
                  openWhatsApp(
                    phone,
                  );
                },
                icon: const Icon(
                    Icons.chat),
                label: const Text(
                  'WhatsApp',
                ),
                style:
                    ElevatedButton
                        .styleFrom(
                  backgroundColor:
                      Colors.green,
                  foregroundColor:
                      Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}