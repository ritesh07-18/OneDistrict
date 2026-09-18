import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'package:onedistrict/features/search/search_screen.dart';
import '../profile/profile_screen.dart';
import '../add_listing/add_listing_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/rating_badge.dart';
import '../../core/widgets/image_placeholder.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/utils/image_utils.dart';
import '../../core/utils/seo_helper.dart';
import '../../core/services/banner_service.dart';
import '../../core/services/home_section_service.dart';
import '../../core/cache/cache_service.dart';
import '../../core/constants/categories.dart';
import '../../core/utils/friendly_greeting.dart';
import '../events/screens/events_browse_screen.dart';
import '../categories/category_listings_screen.dart';
import '../categories/all_categories_screen.dart';
import '../categories/wedding_events_screen.dart';
import '../suggestions/suggestion_center_screen.dart';
import '../../core/services/suggestion_service.dart';
import '../grocery/grocery_home_screen.dart';
import '../../core/utils/auth_gate.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int currentIndex = 0;

  final GlobalKey<_DashboardScreenState> _dashboardKey =
      GlobalKey<_DashboardScreenState>();

  late final List<Widget> pages = <Widget>[
    DashboardScreen(key: _dashboardKey),
    // Grocery ships on web only until the October launch. When it goes
    // live on mobile, replace `kIsWeb` with `true`.
    if (kIsWeb) const GroceryHomeScreen(),
    const SearchScreen(),
    const AddListingScreen(),
    const ProfileScreen(),
  ];

  DateTime? _lastBackPressed;

  /// Tabs that require a signed-in user (Profile, Add Listing, Grocery).
  bool _requiresLogin(int index) {
    if (index < 0 || index >= pages.length) return false;
    return pages[index] is GroceryHomeScreen ||
        pages[index] is AddListingScreen ||
        pages[index] is ProfileScreen;
  }

  Future<void> _selectTab(int value) async {
    if (_requiresLogin(value)) {
      final ok = await requireLogin(context);
      if (!ok || !mounted) return;
      // The greeting reloads so the newly signed-in user's name shows up.
      _dashboardKey.currentState?.loadUserName();
    }
    if (!mounted) return;
    setState(() { currentIndex = value; });
    // Coming back to the Home tab refreshes banners so an admin
    // upload/edit made elsewhere shows up right away.
    if (value == 0) _dashboardKey.currentState?.refreshBanners();
  }

  void _handleBack() {
    if (currentIndex != 0) {
      setState(() => currentIndex = 0);
      return;
    }
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final now = DateTime.now();
    if (_lastBackPressed == null ||
        now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
      _lastBackPressed = now;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('press_back_to_exit')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _lastBackPressed = null;
    if (!kIsWeb) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = kIsWeb &&
              constraints.maxWidth >= ResponsiveLayout.desktopWidth;
          if (!isDesktop) {
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: IndexedStack(
                index: currentIndex,
                children: pages,
              ),
              bottomNavigationBar: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(25),
                    topRight: Radius.circular(25),
                  ),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2)),
                  ],
                ),
                child: BottomNavigationBar(
                  currentIndex: currentIndex,
                  selectedItemColor: const Color(0xFF2563EB),
                  unselectedItemColor: Colors.blueGrey,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  elevation: 10,
                  type: BottomNavigationBarType.fixed,
                  onTap: _selectTab,
                  items: [
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.home),
                      label: Provider.of<LanguageProvider>(context).tr('home'),
                    ),
                    if (kIsWeb)
                      BottomNavigationBarItem(
                        icon: const Icon(Icons.storefront),
                        label: Provider.of<LanguageProvider>(context).tr('grocery'),
                      ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.search),
                      label: Provider.of<LanguageProvider>(context).tr('search'),
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.add_circle),
                      label: Provider.of<LanguageProvider>(context).tr('add'),
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.person),
                      label: Provider.of<LanguageProvider>(context).tr('profile'),
                    ),
                  ],
                ),
              ),
            );
          }

          final scheme = Theme.of(context).colorScheme;
          return Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Column(
                children: [
                  _DesktopTopBar(),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        NavigationRail(
                          selectedIndex: currentIndex,
                          onDestinationSelected: _selectTab,
                          labelType: NavigationRailLabelType.all,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surface
                              .withValues(alpha: 0.45),
                          indicatorColor: const Color(0xFF2563EB)
                              .withValues(alpha: 0.14),
                          selectedIconTheme: const IconThemeData(
                            color: Color(0xFF2563EB),
                          ),
                          selectedLabelTextStyle: const TextStyle(
                            color: Color(0xFF2563EB),
                            fontWeight: FontWeight.w600,
                          ),
                          unselectedIconTheme: IconThemeData(
                            color: scheme.onSurfaceVariant,
                          ),
                          unselectedLabelTextStyle: TextStyle(
                            color: scheme.onSurfaceVariant,
                          ),
                          destinations: [
                            NavigationRailDestination(
                              icon: const Icon(Icons.home_outlined),
                              selectedIcon: const Icon(Icons.home),
                              label: Text(
                                Provider.of<LanguageProvider>(context).tr('home'),
                              ),
                            ),
                            if (kIsWeb)
                              NavigationRailDestination(
                                icon: const Icon(Icons.storefront_outlined),
                                selectedIcon: const Icon(Icons.storefront),
                                label: Text(
                                  Provider.of<LanguageProvider>(context).tr('grocery'),
                                ),
                              ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.search),
                              selectedIcon: const Icon(Icons.search),
                              label: Text(
                                Provider.of<LanguageProvider>(context).tr('search'),
                              ),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.add_circle_outline),
                              selectedIcon: const Icon(Icons.add_circle),
                              label: Text(
                                Provider.of<LanguageProvider>(context).tr('add'),
                              ),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.person_outline),
                              selectedIcon: const Icon(Icons.person),
                              label: Text(
                                Provider.of<LanguageProvider>(context).tr('profile'),
                              ),
                            ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: IndexedStack(
                            index: currentIndex,
                            children: pages,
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
    );
  }
}

/// Compact brand bar shown at the top of the desktop layout.
class _DesktopTopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface.withValues(alpha: 0.55),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 64),
        child: Row(
          children: [
            const SizedBox(width: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/logo.png',
                height: 36,
                width: 36,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'OneDistrict',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                letterSpacing: 0.3,
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(right: 24),
              child: Text(
                'Your District, One App',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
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
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  List<dynamic> listings = [];
  List<Map<String, dynamic>> banners = [];
  bool loading = true;
  static const int _bannerLoopBase = 50000;
  final PageController sliderController = PageController(initialPage: _bannerLoopBase);
  int currentSlide = 0;
  int nextBannerIndex = _bannerLoopBase;
  Timer? sliderTimer;
  List<CategoryItem> homeGridCategories = homeCategories;
  String displayName = '';
  late final AnimationController logoController;
  static const int _featuredLoopBase = 50000;
  final PageController featuredSliderController =
      PageController(viewportFraction: 0.85, initialPage: _featuredLoopBase);
  int nextFeaturedIndex = _featuredLoopBase;
  Timer? featuredTimer;

  /// Number of pages shown in the banner carousel. Always >= 1 (a placeholder
  /// is used when there are no banners) so the PageView's modulo arithmetic on
  /// it can never divide by zero.
  int get _bannerSlideCount => banners.isEmpty ? 1 : banners.length;

  void startAutoSlider() {
    sliderTimer?.cancel();
    sliderTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!sliderController.hasClients) return;
      final slideCount = _bannerSlideCount;
      if (slideCount <= 1) return;
      nextBannerIndex += 1;
      currentSlide = nextBannerIndex % slideCount;
      sliderController.animateToPage(
        nextBannerIndex,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  void syncBannerIndex() {
    if (!sliderController.hasClients) return;
    final page = sliderController.page;
    if (page == null) return;
    nextBannerIndex = page.round();
    final slideCount = _bannerSlideCount;
    currentSlide = nextBannerIndex % slideCount;
  }

  void startFeaturedAutoScroll() {
    featuredTimer?.cancel();
    featuredTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || !featuredSliderController.hasClients) return;
      if (listings.isEmpty) return;
      nextFeaturedIndex += 1;
      featuredSliderController.animateToPage(
        nextFeaturedIndex,
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeInOut,
      );
    });
  }

  void syncFeaturedIndex() {
    if (!featuredSliderController.hasClients) return;
    final page = featuredSliderController.page;
    if (page == null) return;
    nextFeaturedIndex = page.round();
  }

  @override
  void initState() {
    super.initState();
    seo.set(
      title: 'Navratri Dandiya Night & Garba Night Ticket Booking in Balrampur | OneDistrict',
      description:
          'Book Dandiya Night tickets, Garba Night tickets and Navratri event tickets online in Balrampur. Local marketplace for Balrampur District - OneDistrict.',
    );
    WidgetsBinding.instance.addObserver(this);
    logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    trackSession();
    loadBanners();
    loadListings();
    loadHomeSections();
    loadUserName();
    startAutoSlider();
    sliderController.addListener(syncBannerIndex);
    featuredSliderController.addListener(syncFeaturedIndex);
    startFeaturedAutoScroll();
    // Refresh the greeting after the user logs in/out via the login gate.
    Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) loadUserName();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refetch banners when the app comes back to the foreground so admin
    // changes are never stuck behind stale cached data.
    if (state == AppLifecycleState.resumed) refreshBanners();
  }

  Future<void> loadUserName() async {
    final user = Supabase.instance.client.auth.currentUser;
    var name = user?.userMetadata?['name']?.toString().trim() ?? '';
    if (name.isEmpty && user != null) {
      try {
        final data = await Supabase.instance.client
            .from('profiles')
            .select('name')
            .eq('id', user.id)
            .maybeSingle();
        name = data?['name']?.toString().trim() ?? '';
      } catch (_) {}
    }
    if (name.isEmpty && user != null) {
      name = (user.email ?? '').split('@').first;
    }
    if (mounted) setState(() { displayName = name; });
  }

  Future<void> trackSession() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        await Supabase.instance.client.from('user_sessions').insert({
          'user_id': user.id,
        });
      }
    } catch (_) {}
  }

  Future<void> loadBanners() async {
    const cacheKey = 'home_banners';
    final cached = CacheService.get(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      // Show cached banners instantly, then keep fetching fresh data in the
      // background (stale-while-revalidate) so we never serve a stale list
      // for the full cache TTL.
      _applyBanners(cached.cast<Map<String, dynamic>>());
    }
    try {
      final data = await BannerService.getBanners();
      if (data.isNotEmpty) {
        CacheService.set(cacheKey, data);
      } else {
        // No active banners left: drop any cached list so the next visit
        // queries the DB instead of showing stale banners.
        CacheService.invalidate(cacheKey);
      }
      _applyBanners(data);
    } catch (e) {
      debugPrint('Failed to load banners: $e');
    }
  }

  /// Public entry point used by the Home tab + app-resume callbacks.
  void refreshBanners() {
    loadBanners();
  }

  void _applyBanners(List<Map<String, dynamic>> data) {
    if (!mounted) return;
setState(() {
      banners = data.map((e) => Map<String, dynamic>.from(e)).toList();
      if (currentSlide >= banners.length) currentSlide = 0;
    });
    startAutoSlider();
  }

  Future<void> loadListings() async {
    const cacheKey = 'home_featured';
    final cached = CacheService.get(cacheKey);
    if (cached != null) {
      setState(() {
        listings = cached;
        loading = false;
      });
      return;
    }
    try {
      final featuredListings = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .eq('featured', true)
          .order('created_at', ascending: false)
          .limit(10);

      if (mounted) {
        setState(() {
          listings = featuredListings;
          loading = false;
        });
      }
      if (featuredListings.isNotEmpty) CacheService.set(cacheKey, featuredListings);
    } catch (e) {
      if (mounted) setState(() { loading = false; });
    }
  }

  Future<void> loadHomeSections() async {
    const cacheKey = 'home_sections';
    final cached = CacheService.get(cacheKey);
    if (cached != null) {
      final cats = _catsFromSections(cached.cast<HomeSection>());
      if (mounted && cats.isNotEmpty) {
        setState(() { homeGridCategories = cats; });
      }
      return;
    }
    try {
      final sections = await HomeSectionService.getEnabledSections();
      if (sections.isNotEmpty) CacheService.set(cacheKey, sections);
      final cats = _catsFromSections(sections);
      if (mounted && cats.isNotEmpty) {
        setState(() { homeGridCategories = cats; });
      }
    } catch (_) {}
  }

  List<CategoryItem> _catsFromSections(List<HomeSection> sections) {
    final cats = <CategoryItem>[];
    for (final s in sections) {
      if (s.sectionType == 'category') {
        cats.add(categoryItemByName(s.sectionValue));
      } else if (s.sectionType == 'group') {
        cats.add(weddingEventsCategory);
      }
    }
    return cats;
  }

  /// Builds the banner pages for the carousel. Must only be called from
  /// `build()` — it reads `Theme.of(context)` / `Provider.of(context)`.
  List<Widget> _buildBannerPages(BuildContext context) {
    if (banners.isEmpty) {
      // No admin-created banners yet: show a simple, tappable ad placeholder
      // instead of a hardcoded list. As soon as a banner is uploaded it is
      // replaced automatically.
      final tr = Provider.of<LanguageProvider>(context).tr;
      return [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF2563EB), Color(0xFF60A5FA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.campaign_outlined, size: 34, color: Colors.white),
              const SizedBox(height: 10),
              Text(
                tr('banner_placeholder_title'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr('banner_placeholder_contact'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ];
    }
    return banners.map((banner) {
      final raw = banner['image_url']?.toString() ?? '';
      final imageUrl = bannerImageUrl(raw);
      return GestureDetector(
        onTap: () {
          final linkType = banner['link_type']?.toString().trim() ?? '';
          if (linkType == 'event') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EventsBrowseScreen()),
            );
            return;
          }
          final link = banner['link_url']?.toString().trim() ?? '';
          if (link.isNotEmpty) {
            // External link handling can be wired here per `link_url`.
          }
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.contain,
            placeholder: (_, _) => Container(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            errorWidget: (_, _, _) => Container(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Center(
                child: Icon(
                  Icons.image,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  void _openCategory(CategoryItem cat) {
    final Widget screen;
    if (cat.name == weddingEventsCategory.name) {
      screen = const WeddingEventsScreen();
    } else {
      screen = CategoryListingsScreen(category: cat.name);
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> refreshHome() async {
    await Future.wait([loadBanners(), loadListings(), loadHomeSections()]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sliderTimer?.cancel();
    featuredTimer?.cancel();
    sliderController.dispose();
    featuredSliderController.dispose();
    logoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refreshHome,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: ResponsiveContent(
              maxWidth: 1200,
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        ScaleTransition(
                          scale: Tween<double>(begin: 1.0, end: 1.12).animate(
                            CurvedAnimation(parent: logoController, curve: Curves.easeInOut),
                          ),
                          child: Image.asset(
                            'assets/images/logo.png',
                            height: 48,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: _GradientGreeting(
                            text: FriendlyGreeting.dashText(
                              displayName.isEmpty ? null : displayName,
                              hindi:
                                  Provider.of<LanguageProvider>(context).isHindi,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () {
                      Provider.of<LanguageProvider>(context, listen: false).toggleLanguage();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        Provider.of<LanguageProvider>(context).isHindi ? 'EN' : '\u0939\u093F\u0902\u0926\u0940',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Builder(
                  builder: (context) {
                    final bannerPages = _buildBannerPages(context);
                    return PageView.builder(
                      controller: sliderController,
                      itemCount: _bannerLoopBase * 2,
                      itemBuilder: (context, index) =>
                          bannerPages[index % bannerPages.length],
                    );
                  },
                ),
              ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                Provider.of<LanguageProvider>(context).tr('featured'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              if (listings.isEmpty)
                Container(
                  height: 180,
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 10, bottom: 20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black12)],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.location_off, size: 50, color: Colors.grey),
                      const SizedBox(height: 10),
                      Text(Provider.of<LanguageProvider>(context).tr('no_listings_city'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(Provider.of<LanguageProvider>(context).tr('add_listing_location'), style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 330,
                  child: PageView.builder(
                    controller: featuredSliderController,
                    itemCount: _featuredLoopBase * 2,
                    itemBuilder: (context, index) {
                      final listing = listings[index % listings.length];
                      return _FeaturedCard(
                        listing: listing,
                        index: index,
                        controller: featuredSliderController,
                      );
                    },
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                Provider.of<LanguageProvider>(context).tr('categories'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, gridConstraints) {
                  // Mobiles keep the app's exact 4-column layout; desktops
                  // gain more columns as the content area widens.
                  final isDesktop = gridConstraints.maxWidth >=
                      ResponsiveLayout.desktopWidth;
                  final count = isDesktop
                      ? (gridConstraints.maxWidth / 150).floor().clamp(5, 8)
                      : 4;
                  return GridView.count(
                    crossAxisCount: count,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 0.92,
                    children: [
                      for (final cat in homeGridCategories)
                        _CategoryTile(
                          name: cat.name,
                          icon: cat.icon,
                          color: cat.color,
                          onTap: () => _openCategory(cat),
                        ),
                      _CategoryTile(
                        name: 'More',
                        icon: otherCategory.icon,
                        color: otherCategory.color,
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const AllCategoriesScreen()));
                        },
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              _SuggestionCenterCard(),
              const SizedBox(height: 12),
              // _StudentZoneCard(), // TODO: re-enable later
            ],
          ),
          ),
        ),
      ),
      ),
    );
  }
}

class _GradientGreeting extends StatelessWidget {
  final String text;
  const _GradientGreeting({required this.text});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        colors: [Color(0xFF2563EB), Color(0xFF60A5FA)],
      ).createShader(bounds),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.playfairDisplay(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.italic,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String name;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.name,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: Colors.transparent,
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              name == 'More'
                  ? Provider.of<LanguageProvider>(context).tr('more')
                  : Provider.of<LanguageProvider>(context).trCategory(name),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  final dynamic listing;
  final int index;
  final PageController controller;

  const _FeaturedCard({
    required this.listing,
    required this.index,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        double scale = 1.0;
        if (controller.hasClients) {
          final viewportWidth = controller.position.viewportDimension;
          final pageWidth = viewportWidth * controller.viewportFraction;
          final currentPage =
              (controller.offset + (viewportWidth - pageWidth) / 2) / pageWidth;
          final t = (index - currentPage).abs().clamp(0.0, 1.0);
          scale = 1.0 - t * 0.15;
        }
        return Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: 0.6 + 0.4 * ((scale - 0.85) / 0.15),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailsScreen(listing: listing)));
        },
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          child: Card(
            elevation: 6,
            shadowColor: Colors.black26,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (listing['image_url'] != null && listing['image_url'].toString().isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: thumbnailUrl(listing['image_url']),
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => const ImagePlaceholder(),
                    errorWidget: (context, _, _) => const Center(child: Icon(Icons.image, color: Colors.grey)),
                  ),
                Container(
                  margin: const EdgeInsets.only(left: 10, top: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4A017),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('\u2B50 ${Provider.of<LanguageProvider>(context).tr('featured_badge')}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing['title'] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      RatingBadge(listing: listing),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 16, color: Color(0xFF2563EB)),
                          Expanded(
                            child: Text(
                              listing['location'] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        listing['price']?.toString().trim().isNotEmpty == true
                            ? '\u20B9${listing['price']}'
                            : Provider.of<LanguageProvider>(context).tr('contact_for_pricing'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StudentZoneCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF6C63FF), Color(0xFF3F51B5), Color(0xFF1A237E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C63FF).withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.school, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('student_zone'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr('student_zone_desc'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tr('coming_soon'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionCenterCard extends StatefulWidget {
  @override
  State<_SuggestionCenterCard> createState() => _SuggestionCenterCardState();
}

class _SuggestionCenterCardState extends State<_SuggestionCenterCard> {
  Map<String, dynamic>? _top;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final top = await SuggestionService.getTopSuggestion();
    if (mounted) {
      setState(() {
        _top = top;
        _loading = false;
      });
    }
  }

  void _open() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SuggestionCenterScreen()),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFFFFA726), Color(0xFFF4511E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF9800).withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.lightbulb, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('suggestion_center'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr('suggestion_center_desc'),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_forward, color: Colors.white, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            tr('vote_here'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!_loading && _top != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.emoji_events, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${tr('top_suggestion')}: ${_top!['title'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.thumb_up, color: Colors.white.withValues(alpha: 0.9), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${_top!['votes'] ?? 0}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
