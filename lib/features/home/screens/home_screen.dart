import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'package:onedistrict/features/search/screens/search_screen.dart';
import 'package:onedistrict/features/profile/screens/profile_screen.dart';
import 'package:onedistrict/features/add_listing/screens/add_listing_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/rating_badge.dart';
import 'package:onedistrict/core/widgets/listing_image_view.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';
import 'package:onedistrict/features/home/services/banner_service.dart';
import 'package:onedistrict/features/home/services/home_section_service.dart';
import 'package:onedistrict/core/cache/cache_service.dart';
import 'package:onedistrict/core/constants/categories.dart';
import 'package:onedistrict/core/models/category_item.dart';
import 'package:onedistrict/core/utils/friendly_greeting.dart';
// TICKETS-DISABLED: import kept out while the ticket feature is turned off.
// import 'package:onedistrict/features/events/screens/events_browse_screen.dart';
import 'package:onedistrict/features/categories/screens/category_listings_screen.dart';
import 'package:onedistrict/features/categories/screens/all_categories_screen.dart';
import 'package:onedistrict/features/categories/screens/wedding_events_screen.dart';
import 'package:onedistrict/features/suggestions/screens/suggestion_center_screen.dart';
import 'package:onedistrict/features/suggestions/services/suggestion_service.dart';
import 'package:onedistrict/features/grocery/screens/grocery_home_screen.dart';
import 'package:onedistrict/features/home/widgets/floating_nav_bar.dart';
import 'package:onedistrict/features/auth/utils/auth_gate.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/app/app_router.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialTab = 0});

  /// Bottom-navigation tab to open first. Set from the URL on web so a refresh
  /// (or `/#/grocery`) restores the tab the user was on.
  final int initialTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int currentIndex = 0;

  final GlobalKey<_DashboardScreenState> _dashboardKey =
      GlobalKey<_DashboardScreenState>();

  /// Lazily-built tab pages. `null` means "not visited yet" — a tab is only
  /// constructed (and its `initState` network calls fired) the first time the
  /// user opens it. The Home tab (index 0) is always built.
  final List<Widget?> _pages = List<Widget?>.filled(5, null);

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialTab.clamp(0, _pages.length - 1);
    _pages[currentIndex] = _buildPage(currentIndex);
    _applySeo(currentIndex);
  }

  Widget _buildPage(int index) {
    switch (index) {
      case 0:
        return DashboardScreen(key: _dashboardKey);
      case 1:
        return const GroceryHomeScreen();
      case 2:
        return const SearchScreen();
      case 3:
        return const AddListingScreen();
      case 4:
        return const ProfileScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  /// Pushes the browser title/meta copy for the active bottom-navigation tab.
  /// Owned here (rather than each tab screen) because [AddListingScreen] has no
  /// `initState` hook of its own and the tabs stay alive inside the stack, so a
  /// returning user would otherwise keep a stale tab's SEO.
  void _applySeo(int index) {
    switch (index) {
      case 1:
        seo.set(
          title: PageSeo.groceryTitle,
          description: PageSeo.groceryDescription,
          keywords: PageSeo.groceryKeywords,
        );
        break;
      case 2:
        seo.set(
          title: PageSeo.searchTitle,
          description: PageSeo.searchDescription,
          keywords: PageSeo.searchKeywords,
        );
        break;
      case 3:
        seo.set(
          title: PageSeo.addTitle,
          description: PageSeo.addDescription,
          keywords: PageSeo.addKeywords,
        );
        break;
      case 4:
        seo.set(
          title: PageSeo.profileTitle,
          description: PageSeo.profileDescription,
          keywords: PageSeo.profileKeywords,
        );
        break;
      default:
        seo.set(
          title: PageSeo.homeTitle,
          description: PageSeo.homeDescription,
          keywords: PageSeo.homeKeywords,
        );
    }
  }

  /// The tabs in the [IndexedStack], rendering a zero-cost placeholder for any
  /// tab the user has not opened yet.
  List<Widget> _stackChildren() => List<Widget>.generate(
        _pages.length,
        (i) => _pages[i] ?? const SizedBox.shrink(),
        growable: false,
      );

  DateTime? _lastBackPressed;

  /// Tabs that require a signed-in user (Profile, Add Listing, Grocery).
  bool _requiresLogin(int index) => index == 1 || index == 3 || index == 4;

  Future<void> _selectTab(int value) async {
    if (_requiresLogin(value)) {
      final ok = await requireLogin(context);
      if (!ok || !mounted) return;
      // The greeting reloads so the newly signed-in user's name shows up.
      _dashboardKey.currentState?.loadUserName();
    }
    if (!mounted) return;
    setState(() {
      _pages[value] ??= _buildPage(value);
      currentIndex = value;
    });
    _applySeo(value);
    // Only the Home tab animates; pause its carousels while another tab shows.
    _dashboardKey.currentState?.setActive(value == 0);
    // Coming back to the Home tab refreshes banners so an admin
    // upload/edit made elsewhere shows up right away.
    if (value == 0) _dashboardKey.currentState?.refreshBanners();
    // Mirror the tab into the browser URL so a refresh restores it.
    OdRouter.controller.updateTopLocation(OdRoutes.tabPath(value));
  }

  void _handleBack() {
    if (currentIndex != 0) {
      setState(() => currentIndex = 0);
      _applySeo(0);
      OdRouter.controller.updateTopLocation(OdRoutes.home);
      return;
    }
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final now = DateTime.now();
    if (_lastBackPressed == null ||
        now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
      _lastBackPressed = now;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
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
            final tr = Provider.of<LanguageProvider>(context).tr;
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: IndexedStack(
                index: currentIndex,
                children: _stackChildren(),
              ),
              bottomNavigationBar: FloatingNavBar(
                currentIndex: currentIndex,
                onSelected: _selectTab,
                items: [
                  FloatingNavItem(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home,
                    label: tr('home'),
                  ),
                  FloatingNavItem(
                    icon: Icons.storefront_outlined,
                    activeIcon: Icons.storefront,
                    label: tr('grocery'),
                  ),
                  FloatingNavItem(
                    icon: Icons.search_outlined,
                    activeIcon: Icons.search,
                    label: tr('search'),
                  ),
                  FloatingNavItem(
                    icon: Icons.add_circle_outline,
                    activeIcon: Icons.add_circle,
                    label: tr('add'),
                  ),
                  FloatingNavItem(
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                    label: tr('profile'),
                  ),
                ],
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
                            children: _stackChildren(),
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
  bool _bannersLoading = true;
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

  /// Whether the Home tab is currently visible. When false the auto-rotating
  /// carousels and the logo pulse are stopped so they cost no frames.
  bool _active = true;

  /// Pauses or resumes the Home tab's animations. Called by [HomeScreen] when
  /// the user switches tabs.
  void setActive(bool value) {
    if (_active == value) return;
    _active = value;
    if (_active) {
      startAutoSlider();
      startFeaturedAutoScroll();
      if (!logoController.isAnimating) logoController.repeat(reverse: true);
    } else {
      sliderTimer?.cancel();
      featuredTimer?.cancel();
      logoController.stop();
    }
  }

  /// Number of pages shown in the banner carousel. Always >= 1 (a placeholder
  /// is used when there are no banners) so the PageView's modulo arithmetic on
  /// it can never divide by zero.
  int get _bannerSlideCount => banners.isEmpty ? 1 : banners.length;

  void startAutoSlider() {
    sliderTimer?.cancel();
    if (!_active) return;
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
    if (!_active) return;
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
      if (mounted) setState(() => _bannersLoading = false);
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
      _bannersLoading = false;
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
  /// `build()` â€” it reads `Theme.of(context)` / `Provider.of(context)`.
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
      return GestureDetector(
        onTap: () {
          final linkType = banner['link_type']?.toString().trim() ?? '';
          // TICKETS-DISABLED: event banner deep-links are turned off while
          // the ticket feature is off.
          // if (linkType == 'event') {
          //   odPush(context, const EventsBrowseScreen(), location: OdRoutes.events);
          //   return;
          // }
          if (linkType == 'event') {
            return;
          }
          final link = banner['link_url']?.toString().trim() ?? '';
          if (link.isNotEmpty) {
            // External link handling can be wired here per `link_url`.
          }
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: ListingNetworkImage(
            imageUrl: firstImageUrl(raw) ?? raw,
            reqWidth: 1200,
            reqHeight: 675,
            resize: 'contain',
            fit: BoxFit.contain,
          ),
        ),
      );
    }).toList();
  }

  void _openCategory(CategoryItem cat) {
    final Widget screen;
    final String location;
    if (cat.name == weddingEventsCategory.name) {
      screen = const WeddingEventsScreen();
      location = OdRoutes.weddingEvents;
    } else {
      screen = CategoryListingsScreen(category: cat.name);
      location = OdRoutes.categoryDetail(cat.name);
    }
    odPush(context, screen, location: location);
  }

  /// Opens the location selector (current GPS or a point on the map) and
  /// stores the choice in [UserLocationProvider] so nearby feeds react.
  Widget _buildLocationButton(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Consumer<UserLocationProvider>(
      builder: (context, userLocation, _) => Tooltip(
        message: userLocation.hasLocation
            ? tr('change_location')
            : tr('use_my_location'),
        child: GestureDetector(
          onTap: () => showLocationSelector(context),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Color(0xFF2563EB),
              shape: BoxShape.circle,
            ),
            child: Icon(
              userLocation.hasLocation ? Icons.location_on : Icons.my_location,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
      ),
    );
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
                          child: _WelcomeLine(
                            text: FriendlyGreeting.welcomeText(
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
                  const SizedBox(width: 8),
                  _buildLocationButton(context),
                ],
              ),
              const SizedBox(height: 20),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: AspectRatio(
                aspectRatio: 16 / 9,
                child: (_bannersLoading && banners.isEmpty)
                    ? OneDistrictShimmerSkeleton.banner()
                    : Builder(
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
              if (loading)
                OneDistrictShimmerSkeleton.featuredRow()
              else if (listings.isEmpty)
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
                          odPush(context, const AllCategoriesScreen(),
                              location: OdRoutes.categories);
                        },
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              _SuggestionCenterCard(),
              const SizedBox(height: 12),
              // Student Zone is not shipped yet; the card and its call site are
              // removed rather than left commented out. See CHANGELOG.md.
            ],
          ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Small, quiet welcome line beside the logo: "Welcome, Rishabh".
class _WelcomeLine extends StatelessWidget {
  final String text;
  const _WelcomeLine({required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant,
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
          odPush(
            context,
            ListingDetailsScreen(listing: listing),
            location: OdRoutes.listingDetail(listing['id']),
          );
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
                  ListingImageView(imageUrl: listing['image_url'], height: 150),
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
    odPush(context, const SuggestionCenterScreen(), location: OdRoutes.suggestions)
        .then((_) => _load());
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
