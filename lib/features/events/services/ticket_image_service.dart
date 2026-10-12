import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:onedistrict/features/events/services/ticket_transfer.dart';

/// Renders the digital ticket widget to a PNG for Download / Share.
///
/// Uses a [RepaintBoundary] around the ticket so no extra screenshot package
/// is needed — the widget tree is rasterised directly. The actual sharing /
/// saving is delegated to the platform-selected [TicketTransfer] so the same
/// flow works on Android, iOS and web.
class TicketImageService {
  static Future<Uint8List?> capturePng(GlobalKey boundaryKey) async {
    final ctx = boundaryKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    try {
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Renders the ticket and opens the platform share sheet (image + note).
  static Future<bool> shareTicket(
    GlobalKey boundaryKey, {
    required String note,
  }) async {
    final bytes = await capturePng(boundaryKey);
    if (bytes == null) return false;
    return TicketTransfer.shareTicketBytes(bytes, note: note);
  }

  /// Renders the ticket and saves it (photo gallery on mobile, file download
  /// / "Save Image" on web).
  static Future<bool> downloadTicketImage(GlobalKey boundaryKey) async {
    final bytes = await capturePng(boundaryKey);
    if (bytes == null) return false;
    return TicketTransfer.downloadTicketBytes(bytes);
  }
}