import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
class BusinessesScreen extends StatefulWidget {
  const BusinessesScreen({super.key});

  @override
  State<BusinessesScreen> createState() => _BusinessesScreenState();
}

class _BusinessesScreenState extends State<BusinessesScreen> {
  List<dynamic> businesses = [];
  bool loading = true;
  String selectedCity = 'All Cities';

  @override
  void initState() {
    super.initState();
    loadBusinesses();
  }

  Future<void> loadBusinesses() async {
    final data = await Supabase.instance.client
        .from('listings')
.select()
.eq('status', 'approved')
.eq('type', 'Business');
    setState(() {
      businesses = data;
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
  final filteredBusinesses =
    selectedCity == 'All Cities'
        ? businesses
        : businesses.where((business) {
            return (business['district'] ?? '')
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
  ).tr('businesses'),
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
  child: filteredBusinesses.isEmpty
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
     itemCount: filteredBusinesses.length,
      itemBuilder: (context, index) {
        final business =
    filteredBusinesses[index];

        return Card(
  margin: const EdgeInsets.all(10),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ListingDetailsScreen(
            listing: business,
          ),
        ),
      );
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (business['image_url'] != null &&
            business['image_url'].toString().isNotEmpty)
          Image.network(
            business['image_url'],
            height: 120,
            width: double.infinity,
            fit: BoxFit.cover,
          ),

        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                business['title'] ?? '',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(business['location'] ?? ''),
              const SizedBox(height: 6),
              Text(
                business['price']
            ?.toString()
            .trim()
            .isNotEmpty ==
        true
    ? '₹${business['price']}'
    : 'Contact for Pricing',
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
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