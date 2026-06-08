import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  List<dynamic> vehicles = [];
  bool loading = true;
String selectedCity = 'All Cities';
  @override
  void initState() {
    super.initState();
    loadVehicles();
  }

  Future<void> loadVehicles() async {
    final data = await Supabase.instance.client
        .from('listings')
.select()
.eq('status', 'approved')
.eq('type', 'Vehicle');
    setState(() {
      vehicles = data;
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
final filteredVehicles =
    selectedCity == 'All Cities'
        ? vehicles
        : vehicles.where((vehicle) {
            return (vehicle['district'] ?? '')
                    .toString()
                    .toLowerCase() ==
                selectedCity.toLowerCase();
          }).toList();
    return Scaffold(
      appBar: AppBar(
 title: Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('vehicles'),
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
  child: filteredVehicles.isEmpty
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
        itemCount: filteredVehicles.length,
        itemBuilder: (context, index) {
          final vehicle =
    filteredVehicles[index];

return Card(
  margin: const EdgeInsets.all(10),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ListingDetailsScreen(
            listing: vehicle,
          ),
        ),
      );
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vehicle['image_url'] != null &&
            vehicle['image_url'].toString().isNotEmpty)
          Image.network(
            vehicle['image_url'],
            height: 180,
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
                vehicle['title'] ?? '',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(vehicle['location'] ?? ''),
              const SizedBox(height: 6),
              Text(
                vehicle['price']
            ?.toString()
            .trim()
            .isNotEmpty ==
        true
    ? '₹${vehicle['price']}'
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