import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ImageDeduplicationService {
  static Future<String?> uploadImage(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final hash = sha256.convert(bytes).toString();
      final fileName = '$hash.jpg';

      await Supabase.instance.client.storage
          .from('listings')
          .upload(fileName, file, fileOptions: const FileOptions(upsert: true));

      return Supabase.instance.client.storage
          .from('listings')
          .getPublicUrl(fileName);
    } catch (e) {
      return null;
    }
  }
}
