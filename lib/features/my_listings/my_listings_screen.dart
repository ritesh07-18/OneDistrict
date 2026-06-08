import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/edit_listings_screen.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() =>
      _MyListingsScreenState();
}

class _MyListingsScreenState
    extends State<MyListingsScreen> {
  List<dynamic> listings = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadListings();
  }

  Future<void> loadListings() async {
    final userId =
        Supabase.instance.client.auth.currentUser!.id;

    final data = await Supabase.instance.client
        .from('listings')
        .select()
        .eq('user_id', userId)
        .order(
          'created_at',
          ascending: false,
        );

    setState(() {
      listings = data;
      loading = false;
    });
  }

  Future<void> deleteListing(int id) async {
    await Supabase.instance.client
        .from('listings')
        .delete()
        .eq('id', id);

    loadListings();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Listing deleted',
          ),
        ),
      );
    }
  }

  Future<void> showDeleteDialog(
    int id,
  ) async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Delete Listing',
          ),
          content: const Text(
            'Are you sure you want to delete this listing?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                deleteListing(id);
              },
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );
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

    return Scaffold(
      backgroundColor:
          const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          'My Listings',
        ),
        backgroundColor:
            const Color(0xFF0A2E8A),
        foregroundColor:
            Colors.white,
      ),
      body: ListView.builder(
        itemCount: listings.length,
        itemBuilder: (
          context,
          index,
        ) {
          final listing =
              listings[index];

          return Card(
            margin:
                const EdgeInsets.all(10),
           child: ListTile(
  leading: listing['image_url'] != null &&
          listing['image_url']
              .toString()
              .isNotEmpty
      ? ClipRRect(
          borderRadius:
              BorderRadius.circular(10),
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
  maxLines: 2,
  overflow:
      TextOverflow.ellipsis,
  style: const TextStyle(
    fontWeight:
        FontWeight.bold,
  ),
),
              subtitle: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      '${listing['type']} • ${listing['location']}',
    ),

    if (listing['status'] == 'rejected' &&
        listing['rejection_reason'] != null &&
        listing['rejection_reason']
            .toString()
            .isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(
          top: 6,
        ),
        child: Text(
          'Reason: ${listing['rejection_reason']}',
          style: const TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
  ],
),
              trailing: Row(
                mainAxisSize:
                    MainAxisSize.min,
                children: [
                 Container(
  padding: const EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 4,
  ),
  decoration: BoxDecoration(
    color: listing['status'] == 'approved'
        ? Colors.green.shade100
        : listing['status'] == 'rejected'
            ? Colors.red.shade100
            : Colors.orange.shade100,
    borderRadius:
        BorderRadius.circular(8),
  ),
  child: Text(
    listing['status'] ?? 'pending',
    style: const TextStyle(
      fontSize: 12,
    ),
  ),
),
                  IconButton(
                    icon: const Icon(
                      Icons.edit,
                      color: Colors.blue,
                    ),
                   onPressed: () async {
  final updated =
      await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          EditListingScreen(
        listing: listing,
      ),
    ),
  );

  if (updated == true) {
    loadListings();
  }
},
                  ),

                  IconButton(
                    icon: const Icon(
                      Icons.delete,
                      color: Colors.red,
                    ),
                    onPressed: () {
                      showDeleteDialog(
                        listing['id'],
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}