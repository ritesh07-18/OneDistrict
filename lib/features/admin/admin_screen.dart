import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/edit_listings_screen.dart';
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<dynamic> listings = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadPendingListings();
  }

  Future<void> loadPendingListings() async {
 final data = await Supabase.instance.client
    .from('listings')
    .select()
    .neq('status', 'rejected')
    .order('created_at');

    setState(() {
      listings = data;
      loading = false;
    });
  }

  Future<void> approveListing(int id) async {
  try {
    final listing = await Supabase.instance.client
        .from('listings')
        .select()
        .eq('id', id)
        .single();

    print('LISTING = $listing');

    await Supabase.instance.client
        .from('listings')
        .update({
          'status': 'approved',
        })
        .eq('id', id);

    if (listing['type'] == 'Property') {
      final result = await Supabase.instance.client
          .from('properties')
          .insert({
            'title': listing['title'],
            'type': 'Property',
            'location': listing['location'],
            'price': '0',
          })
          .select();

      print('PROPERTY INSERTED = $result');
      
    }

    loadPendingListings();
  } catch (e) {
    print('ERROR = $e');
  }
}
  Future<void> rejectListing(int id) async {
  try {
    final result = await Supabase.instance.client
        .from('listings')
        .update({
          'status': 'rejected',
        })
        .eq('id', id)
        .select();

    print('SUCCESS: $result');
  } catch (e) {
    print('ERROR: $e');
  }

  loadPendingListings();
}

Future<void> approvesListing(int id) async {
  try {
    final result = await Supabase.instance.client
        .from('listings')
        .update({
          'status': 'approved',
        })
        .eq('id', id)
        .select();

    print('SUCCESS: $result');
  } catch (e) {
    print('ERROR: $e');
  }

  loadPendingListings();
}
Future<void> showRejectDialog(int id) async {
  final controller = TextEditingController();

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text(
          'Reject Listing',
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText:
                'Enter rejection reason',
          ),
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
            onPressed: () async {
              await Supabase.instance.client
                  .from('listings')
                  .update({
                'status': 'rejected',
                'rejection_reason':
                    controller.text.trim(),
              })
                  .eq('id', id);

              Navigator.pop(context);

              loadPendingListings();
            },
            child: const Text(
              'Reject',
            ),
          ),
        ],
      );
    },
  );
}
Future<void> toggleFeatured(
  int id,
  bool currentValue,
) async {
  await Supabase.instance.client
      .from('listings')
      .update({
    'featured': !currentValue,
  })
      .eq('id', id);

  loadPendingListings();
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
      appBar: AppBar(
        title: const Text('Admin Panel'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        itemCount: listings.length,
        itemBuilder: (context, index) {
          final listing = listings[index];

          return Card(
            margin: const EdgeInsets.all(10),
            child: ListTile(
              title: Text(
                listing['title'] ?? '',
              ),
             subtitle: Text(
  '${listing['type']} • ${listing['location']}\nStatus: ${listing['status']}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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
      loadPendingListings();
    }
  },
),
                  IconButton(
  icon: Icon(
    listing['featured'] == true
        ? Icons.star
        : Icons.star_border,
    color: Colors.amber,
  ),
  onPressed: () {
    toggleFeatured(
      listing['id'],
      listing['featured'] ?? false,
    );
  },
),
                  IconButton(
                    icon: const Icon(
                      Icons.check,
                      color: Colors.green,
                    ),
                    onPressed: () {
                      approveListing(
                        listing['id'],
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.red,
                    ),
                    onPressed: () {
  showRejectDialog(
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