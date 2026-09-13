import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Compresses image [bytes] to a JPEG (quality 50, fits within ~800x800).
///
/// Uses `compressWithList` so the same code works on every platform:
///  - Mobile: the native flutter_image_compress plugin
///  - Web:    flutter_image_compress_web (browser canvas)
/// On failure the original bytes are returned unchanged, so uploads never
/// break because of a compression hiccup.
class ImageCompressionService {
  static Future<Uint8List> compressBytes(Uint8List input) async {
    try {
      final out = await FlutterImageCompress.compressWithList(
        input,
        quality: 50,
        minWidth: 800,
        minHeight: 800,
        format: CompressFormat.jpeg,
      );
      if (out.isNotEmpty) return out;
    } catch (e) {
      debugPrint('Image compression failed: $e');
    }
    return input;
  }
}