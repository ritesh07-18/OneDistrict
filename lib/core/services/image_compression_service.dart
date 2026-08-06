import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as path;

class ImageCompressionService {
  static Future<File> compress(File file) async {
    final targetPath =
        "${file.parent.path}/${path.basenameWithoutExtension(file.path)}_compressed.jpg";

    final compressed = await FlutterImageCompress.compressAndGetFile(
      file.path,
      targetPath,
      quality: 50,
      minWidth: 800,
      minHeight: 800,
      format: CompressFormat.jpeg,
    );

    if (compressed == null) {
      return file;
    }

    return File(compressed.path);
  }
}