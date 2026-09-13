import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';

/// Web ticket transport.
///
/// share_plus on web converts the data-backed XFile into a browser `File` and
/// opens the native share sheet when available (Safari/iOS → "Save Image").
/// On browsers without a share API the download fallback saves the PNG file.
class TicketTransfer {
  static Future<bool> shareTicketBytes(
    Uint8List bytes, {
    required String note,
  }) async {
    try {
      final name =
          'onedistrict_ticket_${DateTime.now().millisecondsSinceEpoch}.png';
      final xf = XFile.fromData(bytes, mimeType: 'image/png', name: name);
      await SharePlus.instance.share(
        ShareParams(
          text: note,
          files: [xf],
          downloadFallbackEnabled: true,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> downloadTicketBytes(Uint8List bytes) async {
    try {
      final name =
          'onedistrict_ticket_${DateTime.now().millisecondsSinceEpoch}.png';
      final xf = XFile.fromData(bytes, mimeType: 'image/png', name: name);
      await SharePlus.instance.share(
        ShareParams(
          text: '',
          files: [xf],
          downloadFallbackEnabled: true,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}