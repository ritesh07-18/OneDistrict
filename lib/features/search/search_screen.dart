import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  List<dynamic> listings = [];
  bool loading = true;
  String searchText = '';

  @override
  void initState() {
    super.initState();
    loadListings();
  }

  Future<void> loadListings() async {
    final data = await Supabase.instance.client
        .from('listings')
        .select()
        .eq('status', 'approved');

    setState(() {
      listings = data;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = listings.where((listing) {
      final title =
          (listing['title'] ?? '')
              .toString()
              .toLowerCase();

      final location =
          (listing['location'] ?? '')
              .toString()
              .toLowerCase();
final type =
    (listing['type'] ?? '')
        .toString()
        .toLowerCase();

      return title.contains(searchText.toLowerCase()) ||
    location.contains(searchText.toLowerCase()) ||
    type.contains(searchText.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
       title: Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('search'),
),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },
                   decoration: InputDecoration(
  hintText:
      Provider.of<LanguageProvider>(
        context,
      ).tr('search_hint'),
  prefixIcon:
      const Icon(Icons.search),
  border:
      const OutlineInputBorder(),
),
                  ),
                ),
               Expanded(
  child: filtered.isEmpty
      ? const Center(
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: 60,
                color: Colors.grey,
              ),
              SizedBox(height: 12),
              Text(
                'No results found',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Try another keyword',
              ),
            ],
          ),
        )
      : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final listing = filtered[index];

                      return Card(
                        margin: const EdgeInsets.all(10),
                       child: ListTile(
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailsScreen(
          listing: listing,
        ),
      ),
    );
  },

  leading: listing['image_url'] != null &&
          listing['image_url']
              .toString()
              .isNotEmpty
      ? ClipRRect(
          borderRadius:
              BorderRadius.circular(8),
          child: Image.network(
            listing['image_url'],
            width: 60,
            height: 60,
            fit: BoxFit.cover,
          ),
        )
      : const Icon(
          Icons.image,
        ),

  title: Text(
    listing['title'] ?? '',
  ),

  subtitle: Text(
    '${listing['type']}\n${listing['location']}\n₹${listing['price'] ?? 'N/A'}',
  ),

  isThreeLine: true,
),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
                      
                    
