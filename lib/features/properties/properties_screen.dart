import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
class PropertiesScreen extends StatefulWidget {
  const PropertiesScreen({super.key});

  @override
  State<PropertiesScreen> createState() => _PropertiesScreenState();
}

class _PropertiesScreenState extends State<PropertiesScreen> {
  List<dynamic> properties = [];
  bool loading = true;
  String selectedCity = 'All Cities';

  @override
  void initState() {
    super.initState();
    loadProperties();
  }

  Future<void> loadProperties() async {
  final data = await Supabase.instance.client
      .from('listings')
      .select()
      .eq('status', 'approved')
      .eq('type', 'Property');

  print(data);

  setState(() {
    properties = data;
    loading = false;
  });
}
@override
Widget build(BuildContext context) {
  if (loading) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

final filteredProperties =
    selectedCity == 'All Cities'
        ? properties
        : properties.where((property) {
            return (property['district'] ?? '')
                    .toString()
                    .toLowerCase() ==
                selectedCity.toLowerCase();
          }).toList();
  return Scaffold(
    backgroundColor: const Color(0xFFF5F7FA),
    appBar: AppBar(
 title: Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('properties'),
),
  backgroundColor: const Color(0xFF0A2E8A),
  foregroundColor: Colors.white,
),
    body: Column(
  children: [
    const SizedBox(height: 10),

    SizedBox(
      height: 45,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          cityChip('All Cities'),
          cityChip('Balrampur'),
          cityChip('Tulsipur'),
          cityChip('Utraula'),
          cityChip('Pachperwa'),
        ],
      ),
    ),

    Expanded(
  child: filteredProperties.isEmpty
      ? const Center(
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Icon(
                Icons.location_off,
                size: 60,
                color: Colors.grey,
              ),
              SizedBox(height: 12),
              Text(
                'No listings found',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Be the first to add a listing here',
              ),
            ],
          ),
        )
      : ListView.builder(
      itemCount: filteredProperties.length,
      itemBuilder: (context, index) {
       final property =
    filteredProperties[index];

        return Card(
  margin: const EdgeInsets.all(10),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ListingDetailsScreen(
            listing: property,
          ),
        ),
      );
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (property['image_url'] != null &&
            property['image_url'].toString().isNotEmpty)
          Image.network(
            property['image_url'],
            height: 120,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (
              context,
              error,
              stackTrace,
            ) {
              return Container(
                height: 180,
                color: Colors.grey.shade300,
                child: const Center(
                  child: Icon(Icons.image),
                ),
              );
            },
          ),

        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                property['title'] ?? '',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                property['location'] ?? '',
              ),

              const SizedBox(height: 6),

              Text(
                '₹${property['price'] ?? 'N/A'}',
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  ),
);
        
      },
    ),
  ),
  ],
    ),
  );
}
Widget cityChip(String city) {
  final selected =
      selectedCity == city;

  return Padding(
    padding: const EdgeInsets.only(
      left: 8,
    ),
    child: ChoiceChip(
      label: Text(city),
      selected: selected,
      onSelected: (_) {
        setState(() {
          selectedCity = city;
        });
      },
    ),
  );
}
}