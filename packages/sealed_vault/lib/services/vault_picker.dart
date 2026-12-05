import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show ImagePicker, ImageSource;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

enum VaultImportSource { files, gallery, camera }

typedef VaultSourcePicker = Future<VaultSelection> Function(
  VaultImportSource source,
);

class VaultPickerException implements Exception {
  const VaultPickerException(this.message);
  final String message;
}

class VaultSource {
  const VaultSource(this.file, this.name);

  final XFile file;
  final String name;
}

class VaultSelection {
  const VaultSelection(this.files, {this.errors = const []})
    : _mediaPicker = false;

  VaultSelection._fromMedia(List<XFile> files)
    : files = [for (final file in files) VaultSource(file, file.name)],
      errors = const [],
      _mediaPicker = true;

  final List<VaultSource> files;
  final List<String> errors;
  final bool _mediaPicker;

  static const _native = MethodChannel('sealed/private_storage');

  static Future<VaultSelection> pick(VaultImportSource source) async {
    try {
      switch (source) {
        case VaultImportSource.files:
          return await _pickFiles();
        case VaultImportSource.gallery:
          return VaultSelection._fromMedia(
            await ImagePicker().pickMultipleMedia(requestFullMetadata: false),
          );
        case VaultImportSource.camera:
          final camera = ImagePicker();
          if (!camera.supportsImageSource(ImageSource.camera)) {
            throw const VaultPickerException(
              'The camera is unavailable on this device.',
            );
          }
          final photo = await camera.pickImage(
            source: ImageSource.camera,
            requestFullMetadata: false,
          );
          return VaultSelection._fromMedia([?photo]);
      }
    } on PlatformException catch (error) {
      throw VaultPickerException(switch (error.code) {
        'camera_access_denied' || 'camera_access_restricted' =>
          'Camera access is disabled. Check the device settings for Sealed.',
        'photo_access_denied' || 'photo_access_restricted' =>
          'Gallery access is disabled. Check the device settings for Sealed.',
        'no_available_camera' ||
        'camera_unavailable' => 'The camera is unavailable on this device.',
        _ => switch (source) {
          VaultImportSource.files => 'Sealed couldn’t open the file picker.',
          VaultImportSource.gallery => 'Sealed couldn’t open the gallery.',
          VaultImportSource.camera => 'Sealed couldn’t take a photo.',
        },
      });
    }
  }

  static Future<VaultSelection> _pickFiles() async {
    if (Platform.isAndroid) {
      final entries =
          await _native.invokeListMethod<Map<Object?, Object?>>('pickFiles') ??
          [];
      return VaultSelection(
        [
          for (final entry in entries)
            if (entry['path'] case final String filePath)
              VaultSource(XFile(filePath), entry['name'] as String),
        ],
        errors: [
          for (final entry in entries)
            if (entry['error'] case final String error) error,
        ],
      );
    }
    final files = await openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Photos, videos and documents',
          extensions: [
            'jpg',
            'jpeg',
            'heic',
            'heif',
            'png',
            'gif',
            'webp',
            'mp4',
            'mov',
            'm4v',
            'pdf',
            'txt',
          ],
          uniformTypeIdentifiers: [
            'public.jpeg',
            'public.heic',
            'public.heif',
            'public.png',
            'com.compuserve.gif',
            'org.webmproject.webp',
            'public.mpeg-4',
            'com.apple.quicktime-movie',
            'com.apple.m4v-video',
            'com.adobe.pdf',
            'public.plain-text',
          ],
        ),
      ],
    );
    return VaultSelection([
      for (final file in files) VaultSource(file, file.name),
    ]);
  }

  static Future<Directory> _androidStaging() async => Directory(
    path.join((await getTemporaryDirectory()).path, 'sealed-import'),
  );

  static Future<void> clearExpired() async {
    if (!Platform.isAndroid) return;
    await Future.wait([_clearFileStaging(), _discardInterruptedMedia()]);
  }

  static Future<void> eraseTemporaryCopies() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    await clearExpired();
    final cache = await getTemporaryDirectory();
    await _eraseDirectoryContents(cache);
    if (Platform.isIOS) {
      final sandbox = path.dirname(await cache.parent.resolveSymbolicLinks());
      final temporary = Directory.systemTemp;
      if (!await temporary.exists()) return;
      final temporaryPath = await temporary.resolveSymbolicLinks();
      if (path.isWithin(sandbox, temporaryPath) &&
          path.basename(temporaryPath) == 'tmp') {
        await _eraseDirectoryContents(temporary);
      }
    }
  }

  static Future<void> _eraseDirectoryContents(Directory folder) async {
    if (!await folder.exists()) return;
    await for (final entry in folder.list(followLinks: false)) {
      try {
        await entry.delete(recursive: true);
      } on FileSystemException {
        if (await FileSystemEntity.type(entry.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
          rethrow;
        }
      }
    }
  }

  static Future<void> _clearFileStaging() async {
    final folder = await _androidStaging();
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  static Future<void> _discardInterruptedMedia() async {
    // After process death the original main or decoy vault session is gone.
    final lost = await ImagePicker().retrieveLostData();
    await VaultSelection._fromMedia(lost.files ?? []).cleanUp();
  }

  Future<void> cleanUp() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final directory = switch ((Platform.isAndroid, _mediaPicker)) {
      (true, true) => await getTemporaryDirectory(),
      (true, false) => await _androidStaging(),
      _ => Directory.systemTemp,
    };
    if (!await directory.exists()) return;
    final root = await directory.resolveSymbolicLinks();
    for (final file in files) {
      final entry = File(file.file.path);
      try {
        final canonical = await entry.resolveSymbolicLinks();
        if (path.isWithin(root, canonical)) await entry.delete();
      } on FileSystemException {
        // The picker or operating system may already have cleared its copy.
      }
    }
  }
}
