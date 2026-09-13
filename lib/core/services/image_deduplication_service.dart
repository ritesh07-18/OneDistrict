import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ImageDeduplicationService {
  /// Deduplicates by content hash and uploads the image bytes to the
  /// `listings` storage bucket. Returns the public URL or null on failure.
  static Future<String?> uploadImage(Uint8List bytes) async {
    try {
      final hash = sha256.convert(bytes).toString();
      final fileName = '$hash.jpg';

      await Supabase.instance.client.storage
          .from('listings')
          .uploadBinary(fileName, bytes,
              fileOptions: const FileOptions(upsert: true, cacheControl: '31536000'));

      return Supabase.instance.client.storage
          .from('listings')
          .getPublicUrl(fileName);
    } catch (e) {
      return null;
    }
  }
}