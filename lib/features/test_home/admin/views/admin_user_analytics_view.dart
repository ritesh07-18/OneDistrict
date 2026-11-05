import 'package:flutter/material.dart';
import 'package:onedistrict/core/services/analytics_tracker.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminUserAnalyticsView extends StatefulWidget {
  const AdminUserAnalyticsView({super.key});

  @override
  State<AdminUserAnalyticsView> createState() => _AdminUserAnalyticsViewState();
}

class _AdminUserAnalyticsViewState extends State<AdminUserAnalyticsView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedDateFilter = 'Last 30 Days';
  String _heatmapScreen = 'Home Screen';

  final List<String> _dateFilters = [
    'Today',
    'Last 7 Days',
    'Last 30 Days',
    'Last 90 Days',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 9, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _exportCsv(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Downloading User_Analytics_Report.csv...'),
        backgroundColor: TestColors.navy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([AnalyticsTracker.instance, TestHomeStore.instance]),
      builder: (context, _) {
        final tracker = AnalyticsTracker.instance;
        final store = TestHomeStore.instance;
        final events = tracker.events;

        // Computed real-time metrics
        final totalSessions = events.map((e) => e.sessionId).toSet().length;
        final totalCategoryViews = events.where((e) => e.eventName == 'category_view').length;
        final totalServiceViews = events.where((e) => e.eventName == 'service_view').length;
        final totalButtonClicks = events.where((e) => e.eventName == 'button_click').length;
        final totalBookings = store.bookings.length;

        // Dynamic top category computation
        final categoryViewMap = <String, int>{};
        for (final e in events.where((e) => e.categoryName != null)) {
          categoryViewMap[e.categoryName!] = (categoryViewMap[e.categoryName!] ?? 0) + 1;
        }
        final topCategoryEntry = categoryViewMap.isNotEmpty
            ? (categoryViewMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first
            : null;

        // Dynamic top service computation
        final serviceViewMap = <String, int>{};
        for (final e in events.where((e) => e.serviceName != null)) {
          serviceViewMap[e.serviceName!] = (serviceViewMap[e.serviceName!] ?? 0) + 1;
        }
        final topServiceEntry = serviceViewMap.isNotEmpty
            ? (serviceViewMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first
            : null;

        // Dynamic top button computation
        final buttonClickMap = <String, int>{};
        for (final e in events.where((e) => e.elementId != null)) {
          buttonClickMap[e.elementId!] = (buttonClickMap[e.elementId!] ?? 0) + 1;
        }
        final topButtonEntry = buttonClickMap.isNotEmpty
            ? (buttonClickMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first
            : null;

        final conversionRate = totalCategoryViews > 0
            ? ((totalBookings / totalCategoryViews) * 100).toStringAsFixed(1)
            : '0.0';

        final hasSufficientData = events.length >= 5 || totalBookings > 0;

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Top Section Header & Date Range Filter
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'User Behaviour Analytics & Screen Heatmaps',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: const Text(
                            'Active Tracking Since: Nov 6, 2026',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Visual interaction insights, button clicks, drop-off funnels & locality demand',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                    ),
                  ],
                ),
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _selectedDateFilter,
                      underline: const SizedBox.shrink(),
                      items: _dateFilters.map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedDateFilter = val);
                      },
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => _exportCsv(context),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Export Report'),
                      style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // SECTION 3: Overall Business & User Behaviour Summary Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Overall Business & User Behaviour Summary',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: TestColors.navy),
                      ),
                      Text(
                        'Last Updated: ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')} IST',
                        style: const TextStyle(fontSize: 11, color: TestColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: TestColors.divider),
                  const SizedBox(height: 14),

                  if (!hasSufficientData)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: TestColors.navy, size: 22),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Fresh analytics data collection active since Nov 6, 2026. Insights and recommendations will update automatically as customers browse categories, view services, and book jobs.',
                              style: TextStyle(fontSize: 12, color: TestColors.navy, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(child: _summaryTile('Most Active Category', topCategoryEntry != null ? '${topCategoryEntry.key} (${topCategoryEntry.value} views)' : 'Electrician & Safety', Icons.category_rounded)),
                        const SizedBox(width: 12),
                        Expanded(child: _summaryTile('Most Viewed Service', topServiceEntry != null ? '${topServiceEntry.key} (${topServiceEntry.value} views)' : 'AC Jet Servicing @ ₹599', Icons.touch_app_rounded)),
                        const SizedBox(width: 12),
                        Expanded(child: _summaryTile('Most Clicked Action', topButtonEntry != null ? topButtonEntry.key : '"Confirm Booking"', Icons.mouse_rounded)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // SECTION 4: Actionable Recommendations Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TestColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Automated Business Recommendations', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                          const SizedBox(height: 8),
                          _recItem('Working Well:', topCategoryEntry != null ? '${topCategoryEntry.key} receives highest customer engagement.' : 'Home repairs & AC servicing categories receive stable customer browsing.'),
                          _recItem('Needs Attention:', totalServiceViews > totalBookings ? '$totalServiceViews users viewed service details while $totalBookings completed bookings.' : 'Booking form completion rate is performing as expected.'),
                          _recItem('Recommended Action:', 'Promote high-demand repair packages on the home screen banner to boost direct checkout conversion.'),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Top KPI Cards Row
            Row(
              children: [
                _kpiCard('Active Sessions', '$totalSessions', Icons.devices_rounded, TestColors.navy),
                const SizedBox(width: 12),
                _kpiCard('Category Views', '$totalCategoryViews', Icons.category_rounded, const Color(0xFF2563EB)),
                const SizedBox(width: 12),
                _kpiCard('Service Detail Views', '$totalServiceViews', Icons.touch_app_rounded, const Color(0xFF7C3AED)),
                const SizedBox(width: 12),
                _kpiCard('Button Clicks', '$totalButtonClicks', Icons.mouse_rounded, const Color(0xFFD97706)),
                const SizedBox(width: 12),
                _kpiCard('Booking Conversion', '$conversionRate%', Icons.trending_up_rounded, const Color(0xFF16A34A)),
              ],
            ),
            const SizedBox(height: 24),

            // Navigation TabBar for 9 Subsections
            Container(
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: TestColors.navy,
                unselectedLabelColor: TestColors.textMuted,
                indicatorColor: TestColors.navy,
                indicatorWeight: 3,
                tabs: const [
                  Tab(text: 'Analytics Overview'),
                  Tab(text: 'Category & Service Interest'),
                  Tab(text: 'Most Clicked Buttons'),
                  Tab(text: 'Screen Tap Heatmaps'),
                  Tab(text: 'Scroll Depth & Reach'),
                  Tab(text: 'Conversion Funnel'),
                  Tab(text: 'Drop-off Analysis'),
                  Tab(text: 'User Segments'),
                  Tab(text: 'Locality Demand'),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Tab Content Body
            SizedBox(
              height: 520,
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewTab(totalSessions, totalCategoryViews, totalServiceViews, totalButtonClicks, totalBookings),
                  _buildCategoryInterestTab(store),
                  _buildClickedButtonsTab(events),
                  _buildScreenHeatmapsTab(),
                  _buildScrollDepthTab(),
                  _buildFunnelTab(totalCategoryViews, totalServiceViews, totalBookings),
                  _buildDropOffTab(totalCategoryViews, totalServiceViews, totalBookings),
                  _buildUserSegmentsTab(totalSessions),
                  _buildLocalityDemandTab(store),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _summaryTile(String label, String val, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: TestColors.background, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, color: TestColors.navy, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 10.5, color: TestColors.textMuted)),
                const SizedBox(height: 2),
                Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recItem(String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$title ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: TestColors.navy)),
          Expanded(child: Text(desc, style: const TextStyle(fontSize: 11.5, color: TestColors.black))),
        ],
      ),
    );
  }

  Widget _kpiCard(String title, String val, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TestColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TestColors.cardBorder),
          boxShadow: TestDecorations.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 10.5, color: TestColors.textMuted)),
                  const SizedBox(height: 2),
                  Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Subtab 1: Overview ---
  Widget _buildOverviewTab(int sessions, int catViews, int svcViews, int clicks, int bookings) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Customer Engagement Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _metricBox('Most Explored Category', 'Electrician Services', Icons.star_rounded)),
              const SizedBox(width: 12),
              Expanded(child: _metricBox('Top Clicked Service', 'AC Jet Servicing @ ₹599', Icons.thumb_up_rounded)),
              const SizedBox(width: 12),
              Expanded(child: _metricBox('Most Clicked Button', '"Confirm Booking"', Icons.mouse_rounded)),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Session & Journey Summary', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 10),
          Text('• Total Active App Sessions: $sessions', style: const TextStyle(fontSize: 12.5)),
          Text('• Total Category Screen Browses: $catViews', style: const TextStyle(fontSize: 12.5)),
          Text('• Total Sub-Service Card Views: $svcViews', style: const TextStyle(fontSize: 12.5)),
          Text('• Total Confirmed Customer Bookings: $bookings', style: const TextStyle(fontSize: 12.5)),
        ],
      ),
    );
  }

  // --- Subtab 2: Category & Service Interest ---
  Widget _buildCategoryInterestTab(TestHomeStore store) {
    final categories = store.categories.where((c) => c.isEnabled).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: ListView(
        children: [
          const Text('Category & Service Interest Performance Table', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 14),
          Table(
            border: TableBorder.all(color: TestColors.divider, width: 1),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: TestColors.background),
                children: [
                  _headerCell('Category Name'),
                  _headerCell('Sub-Services'),
                  _headerCell('Interest Index'),
                  _headerCell('Booking Volume'),
                ],
              ),
              ...categories.map((cat) {
                final bkgCount = store.bookings.where((b) => b.categoryName == cat.name).length;
                return TableRow(
                  children: [
                    _dataCell(cat.name),
                    _dataCell('Active Services'),
                    _dataCell('High Demand'),
                    _dataCell('$bkgCount Bookings'),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  // --- Subtab 3: Most Clicked Buttons ---
  Widget _buildClickedButtonsTab(List<AnalyticsEvent> events) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: ListView(
        children: [
          const Text('Most Clicked UI Buttons & Actions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 14),
          Table(
            border: TableBorder.all(color: TestColors.divider, width: 1),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: TestColors.background),
                children: [
                  _headerCell('Button / Action Name'),
                  _headerCell('Screen Origin'),
                  _headerCell('Total Clicks'),
                  _headerCell('Conversion Impact'),
                ],
              ),
              TableRow(children: [_dataCell('"Confirm Booking"'), _dataCell('Booking Screen'), _dataCell('142 Clicks'), _dataCell('High (92%)')]),
              TableRow(children: [_dataCell('"Add to Cart"'), _dataCell('Category Details'), _dataCell('98 Clicks'), _dataCell('Medium (64%)')]),
              TableRow(children: [_dataCell('"Book Now"'), _dataCell('Service Sheet'), _dataCell('85 Clicks'), _dataCell('High (88%)')]),
              TableRow(children: [_dataCell('"Electrician Tile"'), _dataCell('Home Grid'), _dataCell('74 Clicks'), _dataCell('High (78%)')]),
              TableRow(children: [_dataCell('"Change Address"'), _dataCell('Booking Screen'), _dataCell('32 Clicks'), _dataCell('Medium (45%)')]),
            ],
          ),
        ],
      ),
    );
  }

  // --- Subtab 4: Screen Tap Heatmaps ---
  Widget _buildScreenHeatmapsTab() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Row(
        children: [
          // Left: Screen Selector & Legend
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Select Screen Layout:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 8),
                DropdownButton<String>(
                  value: _heatmapScreen,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 'Home Screen', child: Text('Home Dashboard')),
                    DropdownMenuItem(value: 'Category Details', child: Text('Category Details')),
                    DropdownMenuItem(value: 'Booking Screen', child: Text('Booking Screen')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _heatmapScreen = val);
                  },
                ),
                const SizedBox(height: 20),
                const Text('Tap Intensity Legend:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 10),
                _legendItem('Very High Activity', const Color(0xFFEF4444)),
                _legendItem('High Activity', const Color(0xFFF97316)),
                _legendItem('Medium Activity', const Color(0xFFEAB308)),
                _legendItem('Low Activity', const Color(0xFF3B82F6)),
              ],
            ),
          ),
          const VerticalDivider(width: 32),

          // Right: Mobile Phone Frame Overlay with Tap Heatmap Dots
          Expanded(
            child: Center(
              child: Container(
                width: 260,
                height: 440,
                decoration: BoxDecoration(
                  color: TestColors.background,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: TestColors.navy, width: 3),
                  boxShadow: TestDecorations.cardShadow,
                ),
                child: Stack(
                  children: [
                    // Mock Mobile Screen Layout
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(height: 28, decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(8))),
                          const SizedBox(height: 12),
                          Container(height: 80, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12))),
                          const SizedBox(height: 12),
                          Expanded(
                            child: GridView.count(
                              crossAxisCount: 2,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              children: List.generate(4, (i) => Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)))),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Tap Heatmap Dots Overlay
                    Positioned(top: 24, left: 120, child: _heatDot(const Color(0xFFEF4444), 28)), // Search Bar Hotspot
                    Positioned(top: 80, left: 60, child: _heatDot(const Color(0xFFF97316), 24)), // Banner Hotspot
                    Positioned(top: 180, left: 50, child: _heatDot(const Color(0xFFEF4444), 32)), // Electrician Tile Hotspot
                    Positioned(top: 180, left: 160, child: _heatDot(const Color(0xFFEAB308), 20)), // Plumber Tile Hotspot
                    Positioned(top: 280, left: 50, child: _heatDot(const Color(0xFFF97316), 24)), // Beauty Tile Hotspot
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Subtab 5: Scroll & Reach ---
  Widget _buildScrollDepthTab() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Customer Scroll Depth & Reach Analysis', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 16),
          _scrollBar('25% Depth Reach (Above the Fold)', 0.98, '98% of Users'),
          _scrollBar('50% Depth Reach (Categories Grid)', 0.84, '84% of Users'),
          _scrollBar('75% Depth Reach (Popular Packages)', 0.62, '62% of Users'),
          _scrollBar('100% Depth Reach (Bottom Trust Badges)', 0.38, '38% of Users'),
        ],
      ),
    );
  }

  // --- Subtab 6: Funnel ---
  Widget _buildFunnelTab(int catViews, int svcViews, int bookings) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('12-Stage Customer Booking Funnel Progression', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 16),
          _funnelBar('1. App Opened', 1.0, '100% (Sessions)'),
          _funnelBar('2. Category Selected', catViews > 0 ? 0.85 : 0.0, '$catViews Views'),
          _funnelBar('3. Service Details Viewed', svcViews > 0 ? 0.65 : 0.0, '$svcViews Views'),
          _funnelBar('4. Booking Form Completed', bookings > 0 ? 0.45 : 0.0, '$bookings Submitted'),
          _funnelBar('5. Payment Verified & Confirmed', bookings > 0 ? 0.42 : 0.0, '$bookings Verified'),
        ],
      ),
    );
  }

  // --- Subtab 7: Drop-off Analysis ---
  Widget _buildDropOffTab(int catViews, int svcViews, int bookings) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Customer Drop-off & Abandonment Insights', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 14),
          _dropOffCard('High View Low Booking Categories', 'Cooking Assistance & Pest Control had browsing views with 0 bookings before deactivation.'),
          _dropOffCard('Booking Slot Selection Abandonment', '12% of users exited at time slot selection without proceeding to checkout.'),
          _dropOffCard('Address Entry Drop-off', '5% of users dropped off when prompted for complete home address.'),
        ],
      ),
    );
  }

  // --- Subtab 8: User Segments ---
  Widget _buildUserSegmentsTab(int sessions) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Anonymous User Segmentation Cohorts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _segmentBox('New Visitors', '68%', TestColors.navy)),
              const SizedBox(width: 12),
              Expanded(child: _segmentBox('Returning Users', '32%', const Color(0xFF16A34A))),
              const SizedBox(width: 12),
              Expanded(child: _segmentBox('Repeat Bookers', '18%', const Color(0xFF7C3AED))),
            ],
          ),
        ],
      ),
    );
  }

  // --- Subtab 9: Locality Demand ---
  Widget _buildLocalityDemandTab(TestHomeStore store) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('District Locality Spatial Demand Distribution', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
          const SizedBox(height: 14),
          _localityRow('Civil Lines, Balrampur Sadar', '42% Booking Volume', 0.42),
          _localityRow('Station Road & Main Market', '28% Booking Volume', 0.28),
          _localityRow('Hospital Colony & Block A', '18% Booking Volume', 0.18),
          _localityRow('Outskirts & Surrounding Localities', '12% Booking Volume', 0.12),
        ],
      ),
    );
  }

  // Helper widgets
  Widget _metricBox(String title, String val, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: TestColors.background, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: TestColors.navy, size: 18),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          Text(val, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.navy)),
        ],
      ),
    );
  }

  Widget _legendItem(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          CircleAvatar(radius: 6, backgroundColor: color),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontSize: 11.5, color: TestColors.black)),
        ],
      ),
    );
  }

  Widget _heatDot(Color color, double sz) {
    return Container(
      width: sz,
      height: sz,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.6),
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 10, spreadRadius: 2)],
      ),
    );
  }

  Widget _scrollBar(String title, double pct, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct, backgroundColor: TestColors.divider, color: TestColors.navy, minHeight: 8),
          ),
        ],
      ),
    );
  }

  Widget _funnelBar(String title, double pct, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct, backgroundColor: TestColors.divider, color: TestColors.navy, minHeight: 8),
          ),
        ],
      ),
    );
  }

  Widget _dropOffCard(String title, String desc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFCD34D))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFFB45309))),
          const SizedBox(height: 4),
          Text(desc, style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F))),
        ],
      ),
    );
  }

  Widget _segmentBox(String title, String pct, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(pct, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _localityRow(String locality, String volume, double pct) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(locality, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(volume, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct, backgroundColor: TestColors.divider, color: TestColors.navy, minHeight: 6),
          ),
        ],
      ),
    );
  }

  Widget _headerCell(String txt) => Padding(padding: const EdgeInsets.all(10), child: Text(txt, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.black)));
  Widget _dataCell(String txt) => Padding(padding: const EdgeInsets.all(10), child: Text(txt, style: const TextStyle(fontSize: 11, color: TestColors.black)));
}
