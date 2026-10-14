import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/admin/services/image_recompress_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';

class ImageRecompressScreen extends StatefulWidget {
  const ImageRecompressScreen({super.key});

  @override
  State<ImageRecompressScreen> createState() => _ImageRecompressScreenState();
}

class _ImageRecompressScreenState extends State<ImageRecompressScreen> {
  bool loading = true;
  bool recompressing = false;
  int done = 0;
  int total = 0;
  String currentFile = '';
  Map<String, dynamic>? result;
  List<Map<String, dynamic>> images = [];

  @override
  void initState() {
    super.initState();
    loadImages();
  }

  Future<void> loadImages() async {
    setState(() { loading = true; });
    try {
      images = await ImageRecompressService.listAllImages();
    } catch (_) {}
    if (mounted) setState(() { loading = false; });
  }

  Future<void> startRecompress() async {
    setState(() {
      recompressing = true;
      done = 0;
      total = 0;
      currentFile = '';
      result = null;
    });
    try {
      final res = await ImageRecompressService.recompressAll(
        onProgress: (d, t, name) {
          if (mounted) setState(() { done = d; total = t; currentFile = name; });
        },
      );
      if (mounted) setState(() { result = res; recompressing = false; });
    } catch (e) {
      if (mounted) {
        setState(() { recompressing = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('recompress_images')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.image, color: Colors.blue, size: 28),
                            const SizedBox(width: 12),
                            Text('${images.length}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                            const SizedBox(width: 8),
                            Text(tr('total_images'), style: const TextStyle(color: Colors.grey)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(tr('recompress_desc'), style: const TextStyle(fontSize: 13, color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (recompressing) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('processing'), style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: total > 0 ? done / total : 0,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 8),
                          Text('$done / $total'),
                          if (currentFile.isNotEmpty)
                            Text(currentFile, style: const TextStyle(fontSize: 12, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ),
                ],
                if (result != null) ...[
                  Card(
                    color: Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green, size: 32),
                          const SizedBox(height: 8),
                          Text(tr('recompress_done'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text('${tr('recompress_saved')}: ${result!['savedMB']} MB'),
                          Text('${tr('recompress_processed')}: ${result!['processed']}'),
                          Text('${tr('recompress_skipped')}: ${result!['skipped']}'),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: recompressing ? null : startRecompress,
                    icon: recompressing
                        ? const SizedBox(width: 20, height: 20, child: OneDistrictThreeDotLoader(dotSize: 6, color: Colors.white))
                        : const Icon(Icons.compress),
                    label: Text(recompressing ? tr('processing') : tr('recompress_now')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
