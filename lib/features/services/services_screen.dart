import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  List<dynamic> services = [];
  bool loading = true;
  String searchText = '';

String selectedCity = 'All Cities';

  @override
  void initState() {
    super.initState();
    loadServices();
  }

  Future<void> loadServices() async {
    final data = await Supabase.instance.client
        .from('listings')
.select()
.eq('status', 'approved')
.eq('type', 'Service');

    setState(() {
      services = data;
      loading = false;
    
     Widget cityChip(String city) {
  final isSelected =
      selectedCity == city;

  return Padding(
    padding: const EdgeInsets.only(
      right: 10,
    ),
    child: ChoiceChip(
      label: Text(
        city,
        style: TextStyle(
          color: isSelected
              ? Colors.white
              : const Color(
                  0xFF0A2E8A,
                ),
          fontWeight:
              FontWeight.w600,
        ),
      ),
      selected: isSelected,
      selectedColor:
          const Color(0xFFFF8C42),
      backgroundColor:
          Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(30),
        side: BorderSide(
          color: isSelected
              ? const Color(
                  0xFFFF8C42,
                )
              : const Color(
                  0xFF0A2E8A,
                ),
        ),
      ),
      onSelected: (_) {
        setState(() {
          selectedCity = city;
        });
      },
    ),
  );
}});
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
final filteredServices =
    selectedCity == 'All Cities'
        ? services
        : services.where(
            (service) {
              return (service['district'] ?? '')
                      .toString()
                      .toLowerCase() ==
                  selectedCity.toLowerCase();
            },
          ).toList();
    return Scaffold(
      appBar: AppBar(
  title: Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('services'),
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
  child: filteredServices.isEmpty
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
        itemCount: filteredServices.length,
        itemBuilder: (context, index) {
          final service =
              filteredServices[index];

          return Card(
            margin:
                const EdgeInsets.all(10),
            clipBehavior:
                Clip.antiAlias,
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ListingDetailsScreen(
                      listing: service,
                    ),
                  ),
                );
              },
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  if (service[
                              'image_url'] !=
                          null &&
                      service[
                              'image_url']
                          .toString()
                          .isNotEmpty)
                    Image.network(
                      service[
                          'image_url'],
                      height: 180,
                      width:
                          double.infinity,
                      fit: BoxFit.cover,
                    ),

                  Padding(
                    padding:
                        const EdgeInsets
                            .all(12),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        Text(
                          service['title'] ??
                              '',
                          style:
                              const TextStyle(
                            fontSize: 18,
                            fontWeight:
                                FontWeight
                                    .bold,
                          ),
                        ),

                        const SizedBox(
                            height: 6),

                        Text(
                          service[
                                  'location'] ??
                              '',
                        ),

                        const SizedBox(
                            height: 6),

                        Text(
                          service['price']
                                      ?.toString()
                                      .trim()
                                      .isNotEmpty ==
                                  true
                              ? '₹${service['price']}'
                              : 'Contact for Pricing',
                          style:
                              const TextStyle(
                            color:
                                Colors.green,
                            fontWeight:
                                FontWeight
                                    .bold,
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