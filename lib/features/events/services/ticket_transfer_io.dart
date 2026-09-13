import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:gal/gal.dart';
import 'dart:io';

/// Native (Android / iOS / desktop) ticket transport:
///  - share via a temporary PNG file + the platform share sheet
///  - download = save the PNG into the device photo gallery
class TicketTransfer {
  static Future<bool> shareTicketBytes(
    Uint8List bytes, {
    required String note,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/ticket_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          text: note,
          files: [XFile(file.path, mimeType: 'image/png')],
          downloadFallbackEnabled: true,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> downloadTicketBytes(Uint8List bytes) async {
    if (!await Gal.hasAccess()) {
      final granted = await Gal.requestAccess();
      if (!granted) return false;
    }
    try {
      await Gal.putImageBytes(
        bytes,
        name: 'onedistrict_ticket_${DateTime.now().millisecondsSinceEpoch}',
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}