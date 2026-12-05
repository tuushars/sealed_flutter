import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class PlaybackFile {
  static Future<Directory> _root() async {
    final cache = await getTemporaryDirectory();
    return Directory(path.join(cache.path, 'sealed-playback'));
  }

  static Future<void> clearExpired() async {
    final root = await _root();
    if (await root.exists()) await root.delete(recursive: true);
  }

  static Future<File> write(Uint8List bytes, String extension) async {
    final root = await (await _root()).create(recursive: true);
    final session = await root.createTemp('preview-');
    try {
      return await File(path.join(session.path, 'preview.$extension'))
          .writeAsBytes(bytes);
    } catch (_) {
      await session.delete(recursive: true);
      rethrow;
    }
  }

  static Future<void> remove(File file) async {
    await file.parent
        .delete(recursive: true)
        .onError<FileSystemException>((_, _) => file.parent);
  }
}
