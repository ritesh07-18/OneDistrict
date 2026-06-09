import 'package:flutter/material.dart';
import 'dart:async';
import 'package:onedistrict/features/search/search_screen.dart';
import '../businesses/businesses_screen.dart';
import '../profile/profile_screen.dart';
import '../properties/properties_screen.dart';
import '../services/services_screen.dart';
import '../vehicles/vehicles_screen.dart';
import '../add_listing/add_listing_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen> {
  int currentIndex = 0;

  final pages = const [
  DashboardScreen(),
  SearchScreen(),
  AddListingScreen(),
  ProfileScreen(),
];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
  backgroundColor:
      const Color(0xFFF4F7FC),
      body: pages[currentIndex],
     bottomNavigationBar: Container(
  decoration: const BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.only(
      topLeft: Radius.circular(25),
      topRight: Radius.circular(25),
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black12,
        blurRadius: 10,
        offset: Offset(0, -2),
      ),
    ],
  ),
  child: BottomNavigationBar(
        currentIndex: currentIndex,
       selectedItemColor:  Color(0xFF0A2E8A),

       unselectedItemColor: Colors.blueGrey,
        backgroundColor: Colors.white,
        elevation: 10,
        type: BottomNavigationBarType.fixed,
        onTap: (value) {
          setState(() {
            currentIndex = value;
          });
        },
       items: [
  BottomNavigationBarItem(
    icon: const Icon(Icons.home),
    label: Provider.of<LanguageProvider>(
      context,
    ).tr('home'),
  ),
  BottomNavigationBarItem(
    icon: const Icon(Icons.search),
    label: Provider.of<LanguageProvider>(
      context,
    ).tr('search'),
  ),
  BottomNavigationBarItem(
    icon: const Icon(Icons.add_circle),
    label: Provider.of<LanguageProvider>(
      context,
    ).tr('add'),
  ),
  BottomNavigationBarItem(
    icon: const Icon(Icons.person),
    label: Provider.of<LanguageProvider>(
      context,
    ).tr('profile'),
  ),
],
      ),
    ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() =>
      _DashboardScreenState();
}

class _DashboardScreenState
    extends State<DashboardScreen> {
  List<dynamic> listings = [];
  List<dynamic> mostViewedListings = [];
  bool loading = true;
  final PageController sliderController =
    PageController();

int currentSlide = 0;

Timer? sliderTimer;
String selectedCity = 'All Cities';
 Widget cityChip(String city) {
  final isSelected =
      selectedCity == city;

  return Padding(
    padding: const EdgeInsets.only(
      right: 10,
    ),
    child: ChoiceChip(
      checkmarkColor: Colors.white,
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
                      Color(0xFF0A2E8A),

      backgroundColor:
          Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(30),
        side: BorderSide(
          color: isSelected
              ? const Color.fromARGB(255, 93, 117, 255)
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
}
void startAutoSlider() {
  sliderTimer = Timer.periodic(
    const Duration(seconds: 4),
    (_) {
      if (!sliderController.hasClients) {
        return;
      }

      currentSlide++;

      if (currentSlide > 3) {
        currentSlide = 0;
      }

      sliderController.animateToPage(
        currentSlide,
        duration:
            const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    },
  );
}
 @override
  void initState() {
    super.initState();
    loadListings();
    startAutoSlider();
  }

  Future<void> loadListings() async {
  final featuredListings =
      await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .eq('featured', true)
          .order(
            'created_at',
            ascending: false,
          );

  final viewedListings =
      await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .order(
            'views',
            ascending: false,
          );

  setState(() {
    listings = featuredListings;
    mostViewedListings = viewedListings;
    loading = false;
  });
}
@override
void dispose() {
  sliderTimer?.cancel();
  sliderController.dispose();
  super.dispose();
}
  @override
  Widget build(BuildContext context) {
    final filteredMostViewed =
    selectedCity == 'All Cities'
        ? mostViewedListings
        : mostViewedListings.where(
            (listing) {
              return (listing['district'] ?? '')
                      .toString()
                      .toLowerCase() ==
                  selectedCity.toLowerCase();
            },
          ).toList();
    return Scaffold(
      backgroundColor:
    const Color.fromARGB(236, 223, 232, 243),
      
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
              const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              

              const SizedBox(height: 8),

             Row(
  mainAxisAlignment:
      MainAxisAlignment.spaceBetween,
  children: [
   Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('hello'),
  style: const TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.bold,
  ),
),
    TextButton(
      onPressed: () {
        Provider.of<LanguageProvider>(
          context,
          listen: false,
        ).toggleLanguage();
      },
      child: Text(
        Provider.of<LanguageProvider>(
          context,
        ).isHindi
            ? 'EN'
            : 'हिंदी',
        style: const TextStyle(
          fontWeight:
              FontWeight.bold,
          fontSize: 16,
        ),
      ),
    ),
  ],
),
const SizedBox(height: 20),
             SizedBox(
  height: 200,
  child: PageView(
    controller: sliderController,
    children: [
      GestureDetector(
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const PropertiesScreen(),
      ),
    );
  },
  child: Container(
    decoration: BoxDecoration(
      borderRadius:
          BorderRadius.circular(20),
      image: const DecorationImage(
        image: AssetImage(
          'assets/images/property.jpg',
        ),
fit: BoxFit.contain,      ),
    ),
  ),
),

      GestureDetector(
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const VehiclesScreen(),
      ),
    );
  },
  child: Container(
    decoration: BoxDecoration(
      borderRadius:
          BorderRadius.circular(20),
      image: const DecorationImage(
        image: AssetImage(
          'assets/images/vehicle.jpg',
        ),
fit: BoxFit.contain,      ),
    ),
  ),
),

      GestureDetector(
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const ServicesScreen(),
      ),
    );
  },
  child: Container(
    decoration: BoxDecoration(
      borderRadius:
          BorderRadius.circular(20),
      image: const DecorationImage(
        image: AssetImage(
          'assets/images/services.jpg',
        ),
fit: BoxFit.contain,      ),
    ),
  ),
),
GestureDetector(
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const BusinessesScreen(),
      ),
    );
  },
  child: Container(
    decoration: BoxDecoration(
      borderRadius:
          BorderRadius.circular(20),
      image: const DecorationImage(
        image: AssetImage(
          'assets/images/business.jpg',
        ),
fit: BoxFit.contain,      ),
    ),
  ),
),
    ],
  ),
),

const SizedBox(height: 12),
               const SizedBox(height: 12),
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

              const SizedBox(height: 24),

             Text(
  '${Provider.of<LanguageProvider>(
    context,
  ).tr('featured')}',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
              

             

const SizedBox(height: 20),
if (filteredMostViewed.isEmpty)
  Container(
    height: 180,
    width: double.infinity,
    margin: const EdgeInsets.only(
      top: 10,
      bottom: 20,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius:
          BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          blurRadius: 10,
          color: Colors.black12,
        ),
      ],
    ),
    child: const Column(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        Icon(
          Icons.location_off,
          size: 50,
          color: Colors.grey,
        ),
        SizedBox(height: 10),
        Text(
          'No listings in this city',
          style: TextStyle(
            fontSize: 18,
            fontWeight:
                FontWeight.bold,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Add your listing in this location',
          style: TextStyle(
            color: Colors.grey,
          ),
        ),
      ],
    ),
  )
else
              SizedBox(
                height: 330,
                child: ListView.builder(
                  scrollDirection:
                      Axis.horizontal,
                  itemCount: listings.length,
                  itemBuilder:
    (context,
        index) {

  final listing = listings[index];

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ListingDetailsScreen(
                              listing:
                                  listing,
                            ),
                            
                          ),
                          
                        );
                      },
                      
                      child: Container(
                        width: 240,
                        margin:
                            const EdgeInsets
                                .only(
                                right:
                                    12),
                       child: Card(
  elevation: 6,
  shadowColor: Colors.black26,
  shape: RoundedRectangleBorder(
    borderRadius:
        BorderRadius.circular(20),
  ),
  clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              if (listing[
                                          'image_url'] !=
                                      null &&
                                  listing[
                                          'image_url']
                                      .toString()
                                      .isNotEmpty)
                               Image.network(
  listing['image_url'],
  height: 150,
                                  width: double
                                      .infinity,
                                  fit: BoxFit
                                      .cover,
                                ),
                                Container(
  margin: const EdgeInsets.only(
    left: 10,
    top: 10,
  ),
  padding: const EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 4,
  ),
  decoration: BoxDecoration(
    color: const Color(
      0xFF0A2E8A,
    ),
    borderRadius:
        BorderRadius.circular(20),
  ),
  child: const Text(
    '⭐ Featured',
    style: TextStyle(
      color: Colors.white,
      fontSize: 12,
      fontWeight: FontWeight.bold,
    ),
  ),
),
                              Padding(
                                padding:
                                    const EdgeInsets
                                        .all(
                                        10),
                                child:
                                    Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                 children: [
  Text(
    listing['title'] ?? '',
    maxLines: 1,
    overflow:
        TextOverflow.ellipsis,
    style: const TextStyle(
      fontSize: 16,
      fontWeight:
          FontWeight.bold,
    ),
  ),

  const SizedBox(height: 8),

  Row(
    children: [
      const Icon(
        Icons.location_on,
        size: 16,
        color: Color(
          0xFF0A2E8A,
        ),
      ),
      Expanded(
        child: Text(
          listing['location'] ??
              '',
          maxLines: 1,
          overflow:
              TextOverflow.ellipsis,
        ),
      ),
    ],
  ),

  const SizedBox(height: 8),

 Text(
  listing['price']
              ?.toString()
              .trim()
              .isNotEmpty ==
          true
      ? '₹${listing['price']}'
      : 'Contact for Pricing',
  style: const TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: Color(
      0xFF0A2E8A,
    ),
  ),
),
],
                                    ),
                                  
                                ),
                              
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              
              const SizedBox(height: 24),

Text(
  '${Provider.of<LanguageProvider>(
    context,
  ).tr('most_viewed')}',
  style: TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.bold,
  ),
),

const SizedBox(height: 12),
if (filteredMostViewed.isEmpty)
  Container(
    height: 180,
    width: double.infinity,
    margin: const EdgeInsets.only(
      top: 10,
      bottom: 20,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius:
          BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          blurRadius: 10,
          color: Colors.black12,
        ),
      ],
    ),
    child: const Column(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        Icon(
          Icons.location_off,
          size: 50,
          color: Colors.grey,
        ),
        SizedBox(height: 10),
        Text(
          'No listings in this city',
          style: TextStyle(
            fontSize: 18,
            fontWeight:
                FontWeight.bold,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Add your listing in this location',
          style: TextStyle(
            color: Colors.grey,
          ),
        ),
      ],
    ),
  )
else
SizedBox(
  height: 330,
  child: ListView.builder(
    scrollDirection: Axis.horizontal,
    itemCount: filteredMostViewed.length,
    itemBuilder: (context, index) {

  final filteredMostViewed =
    selectedCity == 'All Cities'
        ? mostViewedListings
        : mostViewedListings.where(
            (listing) {
              return (listing['district'] ?? '')
                      .toString()
                      .toLowerCase() ==
                  selectedCity.toLowerCase();
            },
          ).toList();

  final listing =
      filteredMostViewed[index];

      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ListingDetailsScreen(
                listing: listing,
              ),
            ),
          );
        },
        child: Container(
          width: 240,
          margin: const EdgeInsets.only(right: 12),
          child: Card(
  elevation: 6,
  shadowColor: Colors.black26,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(20),
  ),
  clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                if (listing['image_url'] != null &&
                    listing['image_url']
                        .toString()
                        .isNotEmpty)
                  Image.network(
                    listing['image_url'],
                    height: 130,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                  Container(
  margin: const EdgeInsets.only(
    left: 10,
    top: 10,
  ),
  padding: const EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 4,
  ),
  decoration: BoxDecoration(
    color: const Color(0xFF0A2E8A),
    borderRadius:
        BorderRadius.circular(20),
  ),
  child: const Text(
    '🔥 Most Viewed',
    style: TextStyle(
      color: Colors.white,
      fontSize: 12,
      fontWeight: FontWeight.bold,
    ),
  ),
),
                Padding(
                  padding:
                      const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
  Text(
    listing['title'] ?? '',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.bold,
    ),
  ),

  const SizedBox(height: 8),

  Row(
    children: [
      const Icon(
        Icons.location_on,
        size: 16,
        color:             Color(0xFF0A2E8A),

      ),
      Expanded(
        child: Text(
          listing['location'] ?? '',
          maxLines: 1,
          overflow:
              TextOverflow.ellipsis,
        ),
      ),
    ],
  ),

  const SizedBox(height: 8),

  Text(
    '👁 ${listing['views'] ?? 0} views',
    style: const TextStyle(
      color: Color(0xFF0A2E8A),
      fontWeight: FontWeight.bold,
    ),
  ),
],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  ),
),

              const SizedBox(height: 24),

              Text(
  Provider.of<LanguageProvider>(
    context,
  ).tr('categories'),
  style: const TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.bold,
  ),
),

              const SizedBox(height: 14),

              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing:
                    12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics:
                    const NeverScrollableScrollPhysics(),
                childAspectRatio:
                    1.1,
                children: [
                  _DashboardTile(
                    title: Provider.of<LanguageProvider>(
  context,
).tr('services'),
                    icon: Icons
                        .handyman,
                    color:
                        Colors.orange,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const ServicesScreen(),
                        ),
                      );
                    },
                  ),
                  _DashboardTile(
                   title: Provider.of<LanguageProvider>(
  context,
).tr('vehicles'),
                    icon: Icons
                        .directions_car,
                    color:
                        Colors.blue,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const VehiclesScreen(),
                        ),
                      );
                    },
                  ),
                  _DashboardTile(
                   title: Provider.of<LanguageProvider>(
  context,
).tr('properties'),
                    icon: Icons
                        .home_work,
                    color:
                        Colors.green,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const PropertiesScreen(),
                        ),
                      );
                    },
                  ),
                  _DashboardTile(
                    title: Provider.of<LanguageProvider>(
  context,
).tr('businesses'),
                    icon:
                        Icons.business,
                    color:
                        Colors.purple,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const BusinessesScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _DashboardTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(
                icon,
                color: color,
                size: 30,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}