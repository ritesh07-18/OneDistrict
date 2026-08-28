import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class ImageRecompressService {
  static final _client = Supabase.instance.client;
  static const _bucket = 'listings';

  static Future<List<Map<String, dynamic>>> listAllImages() async {
    final files = await _client.storage.from(_bucket).list();
    return files
        .where((f) =>
            f.name.endsWith('.jpg') ||
            f.name.endsWith('.jpeg') ||
            f.name.endsWith('.png') ||
            f.name.endsWith('.webp'))
        .map((f) => {'name': f.name, 'size': f.metadata?['size'] ?? 0})
        .toList();
  }

  static Future<Map<String, dynamic>> recompressAll({
    void Function(int done, int total, String current)? onProgress,
  }) async {
    final files = await _client.storage.from(_bucket).list();
    final images = files
        .where((f) =>
            f.name.endsWith('.jpg') ||
            f.name.endsWith('.jpeg') ||
            f.name.endsWith('.png') ||
            f.name.endsWith('.webp'))
        .toList();

    int done = 0;
    int savedBytes = 0;
    int skipped = 0;

    for (final file in images) {
      done++;
      onProgress?.call(done, images.length, file.name);

      try {
        final data = await _client.storage.from(_bucket).download(file.name);
        if (data.length < 50000) {
          skipped++;
          continue;
        }

        final sourceFile = File('${Directory.systemTemp.path}/${file.name}');
        await sourceFile.writeAsBytes(data);

        final targetPath = '${Directory.systemTemp.path}/${file.name}_compressed.jpg';
        final compressed = await FlutterImageCompress.compressAndGetFile(
          sourceFile.path,
          targetPath,
          quality: 55,
          minWidth: 800,
          minHeight: 800,
          format: CompressFormat.jpeg,
        );

        if (compressed == null) continue;

        final compressedBytes = await compressed.readAsBytes();
        savedBytes += data.length - compressedBytes.length;

        await _client.storage.from(_bucket).uploadBinary(
              file.name,
              compressedBytes,
              fileOptions: const FileOptions(upsert: true),
            );

        await File(compressed.path).delete();
      } catch (_) {
        skipped++;
      }
    }

    return {
      'total': images.length,
      'processed': done - skipped,
      'skipped': skipped,
      'savedBytes': savedBytes,
      'savedMB': (savedBytes / 1048576).toStringAsFixed(2),
    };
  }
}
