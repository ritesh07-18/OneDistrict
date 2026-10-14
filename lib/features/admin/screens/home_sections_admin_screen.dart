import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/home/services/home_section_service.dart';

class HomeSectionsAdminScreen extends StatefulWidget {
  const HomeSectionsAdminScreen({super.key});

  @override
  State<HomeSectionsAdminScreen> createState() => _HomeSectionsAdminScreenState();
}

class _HomeSectionsAdminScreenState extends State<HomeSectionsAdminScreen> {
  List<HomeSection> sections = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadSections();
  }

  Future<void> loadSections({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      await HomeSectionService.ensureCategorySections();
      final data = await HomeSectionService.getAllSections();
      if (mounted) {
        setState(() {
          sections = data;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
        _showSnack(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_load_sections', {'error': Provider.of<LanguageProvider>(context, listen: false).tr('error_generic')}));
      }
    }
  }

  Future<void> move(int from, int to) async {
    if (to < 0 || to >= sections.length || from == to) return;
    setState(() {
      final item = sections.removeAt(from);
      sections.insert(to, item);
    });
    await persistOrder();
  }

  Future<void> persistOrder() async {
    for (int i = 0; i < sections.length; i++) {
      try {
        await HomeSectionService.updateOrder(sections[i].id, i + 1);
      } catch (e) {
        if (!mounted) return;
        final lp = Provider.of<LanguageProvider>(context, listen: false);
        _showSnack(lp.trWith('failed_save_order', {'error': lp.tr('error_generic')}));
        return;
      }
    }
  }

  Future<void> toggle(HomeSection section, bool value) async {
    try {
      await HomeSectionService.toggleEnabled(section.id, value);
      if (!mounted) return;
      loadSections(silent: true);
    } catch (e) {
      if (!mounted) return;
      final lp = Provider.of<LanguageProvider>(context, listen: false);
      _showSnack(lp.trWith('failed_update_section', {'error': lp.tr('error_generic')}));
    }
  }

  void _showSnack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('home_sections')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : sections.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.view_week, size: 60, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(tr('no_sections'), style: const TextStyle(fontSize: 18)),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: const Color(0xFFE3F2FD),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Text(
                        tr('sections_hint'),
                        style: const TextStyle(fontSize: 13, color: Color(0xFF2563EB)),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: sections.length,
                        itemBuilder: (context, index) {
                          final section = sections[index];
                          final isOn = section.enabled;
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isOn ? const Color(0xFF2563EB) : Colors.grey,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          section.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: isOn ? Colors.black : Colors.grey,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          section.sectionType == 'type'
                                              ? trWith('type_label', {'value': section.sectionValue})
                                              : section.sectionType == 'group'
                                                  ? tr('group')
                                                  : tr('category'),
                                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.arrow_upward, size: 20),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: index == 0 ? null : () => move(index, index - 1),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.arrow_downward, size: 20),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: index == sections.length - 1
                                        ? null
                                        : () => move(index, index + 1),
                                  ),
                                  Switch(
                                    value: isOn,
                                    onChanged: (v) => toggle(section, v),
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

  String Function(String, Map<String, String>) get trWith => Provider.of<LanguageProvider>(context).trWith;
}
