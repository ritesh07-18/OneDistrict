import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/app/app_navigator.dart';
import 'package:onedistrict/app/widgets/notification_listener.dart';
import 'package:onedistrict/core/utils/web_url.dart';
import 'package:onedistrict/features/admin/screens/admin_web_portal.dart';
import 'package:onedistrict/features/businesses/screens/businesses_screen.dart';
import 'package:onedistrict/features/categories/screens/all_categories_screen.dart';
import 'package:onedistrict/features/categories/screens/category_listings_screen.dart';
import 'package:onedistrict/features/categories/screens/other_categories_screen.dart';
import 'package:onedistrict/features/categories/screens/wedding_events_screen.dart';
// TICKETS-DISABLED: imports kept out while the ticket feature is turned off.
// import 'package:onedistrict/features/events/screens/event_details_screen.dart';
// import 'package:onedistrict/features/events/screens/events_browse_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_shop_detail_screen.dart';
import 'package:onedistrict/features/grocery/screens/my_orders_screen.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/features/home/screens/home_screen.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/features/services/screens/services_screen.dart';
import 'package:onedistrict/features/splash/screens/splash_screen.dart';
import 'package:onedistrict/features/suggestions/screens/suggestion_center_screen.dart';
import 'package:onedistrict/features/vehicles/screens/vehicles_screen.dart';

/// Canonical web locations. Every mapped screen has a stable, shareable URL so
/// refreshing the browser (or opening a shared link) restores that screen
/// instead of dropping the user back on Home.
///
/// Navigation itself stays imperative; the URL is mirrored by
/// [OdRouteObserver] and rebuilt on boot by [OdRouter]. Screens that are not in
/// this table still work — they simply do not grow a URL history entry, so a
/// refresh falls back to the nearest mapped ancestor.
class OdRoutes {
  const OdRoutes._();

  // Bottom-navigation tabs (rendered inside [HomeScreen]).
  static const String home = '/';
  static const String grocery = '/grocery';
  static const String search = '/search';
  static const String add = '/add';
  static const String profile = '/profile';

  // Pushed screens.
  static const String listing = '/listing';
  static const String category = '/category';
  static const String categories = '/categories';
  static const String otherCategories = '/other-categories';
  static const String weddingEvents = '/wedding-events';
  static const String events = '/events';
  static const String event = '/event';
  static const String suggestions = '/suggestions';
  static const String myOrders = '/my-orders';
  static const String order = '/order';
  static const String shop = '/shop';
  static const String vehicles = '/vehicles';
  static const String businesses = '/businesses';
  static const String services = '/services';

  static const List<String?> _tabPaths = <String?>[
    home,
    grocery,
    search,
    add,
    profile,
  ];

  static String listingDetail(Object? id) => '$listing/$id';
  static String categoryDetail(String name) =>
      '$category/${Uri.encodeComponent(name)}';
  static String eventDetail(Object? id) => '$event/$id';
  static String orderDetail(Object? id) => '$order/$id';
  static String shopDetail(Object? id) => '$shop/$id';

  /// The URL for bottom-navigation tab [index] (0..4).
  static String tabPath(int index) =>
      (index >= 0 && index < _tabPaths.length) ? _tabPaths[index]! : home;

  /// Tab index for [path], or `null` when [path] is not a tab URL.
  static int? tabIndexForPath(String path) {
    final normalized = normalize(path);
    final index = _tabPaths.indexOf(normalized);
    return index >= 0 ? index : null;
  }

  /// Strips query/fragment, ensures a leading slash and no trailing slash, and
  /// maps an empty string to `/`.
  static String normalize(String raw) {
    var p = raw;
    final q = p.indexOf('?');
    if (q >= 0) p = p.substring(0, q);
    final h = p.indexOf('#');
    if (h >= 0) p = p.substring(0, h);
    if (p.isEmpty) return home;
    if (!p.startsWith('/')) p = '/$p';
    if (p.length > 1 && p.endsWith('/')) p = p.substring(0, p.length - 1);
    return p;
  }

  /// Builds the screen for a mapped non-tab [path], or `null` when unknown.
  static Widget? screenForLocation(String path) {
    final normalized = normalize(path);
    final segments =
        normalized.split('/').where((s) => s.isNotEmpty).toList(growable: false);
    if (segments.isEmpty) return const HomeScreen();

    switch (segments.first) {
      case 'listing':
        if (segments.length >= 2) return _ListingByIdScreen(id: segments[1]);
        return null;
      case 'category':
        if (segments.length >= 2) {
          return CategoryListingsScreen(
            category: Uri.decodeComponent(segments[1]),
          );
        }
        return null;
      case 'categories':
        return const AllCategoriesScreen();
      case 'other-categories':
        return const OtherCategoriesScreen();
      case 'wedding-events':
        return const WeddingEventsScreen();
      // TICKETS-DISABLED: event browsing / event detail routes are turned off
      // while the ticket feature is off. Deep links fall back to Home.
      // case 'events':
      //   return const EventsBrowseScreen();
      // case 'event':
      //   if (segments.length >= 2) {
      //     return EventDetailsScreen(eventId: segments[1]);
      //   }
      //   return null;
      case 'suggestions':
        return const SuggestionCenterScreen();
      case 'my-orders':
        return const MyOrdersScreen();
      case 'order':
        if (segments.length >= 2) {
          return OrderTrackingScreen(orderId: int.tryParse(segments[1]) ?? 0);
        }
        return null;
      case 'shop':
        if (segments.length >= 2) {
          return GroceryShopDetailScreen(
            shopId: int.tryParse(segments[1]) ?? 0,
            shopName: '',
          );
        }
        return null;
      case 'vehicles':
        return const VehiclesScreen();
      case 'businesses':
        return const BusinessesScreen();
      case 'services':
        return const ServicesScreen();
      default:
        return null;
    }
  }
}

/// Pushes [screen] on top of the current route and, on web, records [location]
/// in the address bar so the page survives a refresh.
Future<T?> odPush<T>(
  BuildContext context,
  Widget screen, {
  String? location,
}) {
  return Navigator.of(context).push<T>(
    MaterialPageRoute<T>(
      settings: RouteSettings(name: location),
      builder: (_) => screen,
    ),
  );
}

/// Wires the imperative [Navigator] to the browser history. One instance is
/// shared through [OdRouter.controller].
class OdNavigatorController {
  OdNavigatorController() {
    // The address bar is already correct for the screen built from the initial
    // URL, so ignore navigator events until the first frame has rendered.
    WidgetsBinding.instance.addPostFrameCallback((_) => _suppress = false);
    webUrl.setPopHandler(onBrowserPop);
  }

  final List<_StackEntry> _stack = <_StackEntry>[];
  bool _suppress = true;

  /// The location currently reflected in the address bar (nearest mapped
  /// ancestor when the top route has no name).
  String get currentLocation {
    for (var i = _stack.length - 1; i >= 0; i--) {
      final name = _stack[i].name;
      if (name != null && name.isNotEmpty) return name;
    }
    return OdRoutes.home;
  }

  void onPush(Route<dynamic>? route, Route<dynamic>? previousRoute) {
    final name = route?.settings.name;
    _stack.add(_StackEntry(route, name));
    if (_suppress) return;
    if (name != null && name.isNotEmpty) webUrl.push(name);
  }

  void onPop(Route<dynamic>? route, Route<dynamic>? previousRoute) {
    _stack.removeWhere((e) => identical(e.route, route));
    if (_suppress) return;
    _syncUrlToCurrent();
  }

  void onReplace(Route<dynamic>? newRoute, Route<dynamic>? oldRoute) {
    for (final entry in _stack) {
      if (identical(entry.route, oldRoute)) {
        entry.route = newRoute;
        entry.name = newRoute?.settings.name;
      }
    }
    if (_suppress) return;
    _syncUrlToCurrent();
  }

  void onRemove(Route<dynamic>? route, Route<dynamic>? previousRoute) {
    _stack.removeWhere((e) => identical(e.route, route));
    if (_suppress) return;
    _syncUrlToCurrent();
  }

  /// Called by [HomeScreen] when the user switches bottom-navigation tabs.
  void updateTopLocation(String location) {
    if (_stack.isEmpty) {
      _stack.add(_StackEntry(null, location));
    } else {
      _stack.last.name = location;
    }
    if (!_suppress) webUrl.replace(location);
  }

  /// Browser back/forward. The browser has already moved, so we pop the
  /// navigator to the matching entry (or rebuild it when going forward).
  void onBrowserPop(String rawPath) {
    final target = OdRoutes.normalize(rawPath);
    final navigator = appNavigatorKey.currentState;
    final index = _stack.lastIndexWhere((e) => e.name == target);

    if (index >= 0 && navigator != null) {
      _suspend();
      final count = _stack.length - 1 - index;
      for (var i = 0; i < count; i++) {
        navigator.pop();
      }
      return;
    }

    final screen = OdRoutes.screenForLocation(target);
    if (index < 0 && screen != null && navigator != null) {
      _suspend();
      navigator.push(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: target),
          builder: (_) => screen,
        ),
      );
      return;
    }

    // Unknown location: leave the user where they are and restore the URL.
    _syncUrlToCurrent();
  }

  void _syncUrlToCurrent() {
    final location = currentLocation;
    if (location != webUrl.path) webUrl.replace(location);
  }

  void _suspend() {
    _suppress = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _suppress = false);
  }
}

class _StackEntry {
  _StackEntry(this.route, this.name);

  Route<dynamic>? route;
  String? name;
}

/// Feeds navigator transitions into [OdNavigatorController].
class OdRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      OdRouter.controller.onPush(route, previousRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      OdRouter.controller.onPop(route, previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      OdRouter.controller.onReplace(newRoute, oldRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      OdRouter.controller.onRemove(route, previousRoute);
}

/// Route factory + initial-stack builder for [MaterialApp].
class OdRouter {
  const OdRouter._();

  static final OdNavigatorController controller = OdNavigatorController();

  /// Navigator observer handed to `MaterialApp.navigatorObservers`.
  static final OdRouteObserver observer = OdRouteObserver();

  /// Route table used by `MaterialApp.onGenerateRoute`.
  static Route<dynamic>? routeFor(RouteSettings settings) {
    final name = settings.name;
    if (name == null || name == OdRoutes.home) {
      return MaterialPageRoute<void>(settings: settings, builder: (_) => _shell());
    }
    if (kIsWeb && AdminWebPortal.isFoundersRoute()) {
      return MaterialPageRoute<void>(settings: settings, builder: (_) => _shell());
    }
    final screen = OdRoutes.screenForLocation(name);
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => screen ?? _shell(),
    );
  }

  /// Rebuilds the navigator stack from the URL the browser loaded, so a refresh
  /// or a shared deep link opens the same screen.
  static List<Route<dynamic>> initialRoutes(String initialRoute) {
    final path = OdRoutes.normalize(initialRoute);

    if (kIsWeb && AdminWebPortal.isFoundersRoute()) {
      return <Route<dynamic>>[_route(path, _shell())];
    }
    // Plain root: keep the splash -> home boot the mobile app uses.
    if (path == OdRoutes.home) {
      return <Route<dynamic>>[_route(OdRoutes.home, _shell())];
    }

    final tab = OdRoutes.tabIndexForPath(path);
    if (tab != null) {
      return <Route<dynamic>>[_route(path, _wrappedHome(tab))];
    }

    final screen = OdRoutes.screenForLocation(path);
    if (screen == null) {
      return <Route<dynamic>>[_route(OdRoutes.home, _shell())];
    }
    return <Route<dynamic>>[
      _route(OdRoutes.home, _wrappedHome(0)),
      _route(path, screen),
    ];
  }

  static MaterialPageRoute<void> _route(String name, Widget child) =>
      MaterialPageRoute<void>(
        settings: RouteSettings(name: name),
        builder: (_) => child,
      );

  static Widget _wrappedHome(int tab) =>
      NotificationListenerWrapper(child: HomeScreen(initialTab: tab));

  static Widget _shell() => NotificationListenerWrapper(
        child: kIsWeb && AdminWebPortal.isFoundersRoute()
            ? const AdminWebPortal()
            : const SplashScreen(),
      );
}

/// Restores a listing from the DB by id when only a URL is available (deep
/// link / refresh). Listings are passed around as maps elsewhere, so this thin
/// loader keeps [ListingDetailsScreen] unchanged.
class _ListingByIdScreen extends StatefulWidget {
  const _ListingByIdScreen({required this.id});

  final String id;

  @override
  State<_ListingByIdScreen> createState() => _ListingByIdScreenState();
}

class _ListingByIdScreenState extends State<_ListingByIdScreen> {
  late final Future<Map<String, dynamic>?> _future = _load();

  Future<Map<String, dynamic>?> _load() async {
    try {
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('id', widget.id)
          .maybeSingle();
      return data == null ? null : Map<String, dynamic>.from(data);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final listing = snapshot.data;
        if (listing == null) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
            body: const Center(child: Text('This listing is no longer available.')),
          );
        }
        return ListingDetailsScreen(listing: listing);
      },
    );
  }
}
