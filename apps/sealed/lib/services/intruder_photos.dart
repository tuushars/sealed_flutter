import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sealed_vault/sealed_vault.dart';

class IntruderPhotos {
  static const _permissions = MethodChannel('sealed/intruder_camera');

  final _repository = LocalVaultRepository(realm: 'intruder-log');

  Future<bool> authorize() async =>
      await _permissions.invokeMethod<bool>('authorize') ?? false;

  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> capture(int time, List<int> retained) async {
    if (!_foreground) return;
    try {
      if (await _permissions.invokeMethod<bool>('authorized') != true) return;
      await WidgetsBinding.instance.endOfFrame.timeout(
        const Duration(seconds: 1),
      );
      if (!_foreground) return;
      final cameras = await availableCameras();
      final front = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.front)
          .firstOrNull;
      if (front == null || !_foreground) return;
      final controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      XFile? photo;
      try {
        await controller.initialize();
        if (!_foreground) return;
        photo = await controller.takePicture();
        if (!_foreground) return;
        await _repository.addFile(VaultSource(photo, _name(time)));
      } finally {
        try {
          await controller.dispose();
        } finally {
          if (photo != null) {
            await File(photo.path)
                .delete()
                .onError<FileSystemException>((_, _) => File(photo!.path));
          }
        }
      }
      final retainedNames = retained.map(_name).toSet();
      for (final photo in await _repository.list()) {
        if (!retainedNames.contains(photo.name)) {
          await _repository.delete(photo);
        }
      }
    } catch (_) {
      // A denied, unavailable, or interrupted camera never changes the PIN result.
    }
  }

  Future<Uint8List?> read(int time) async {
    final matching = (await _repository.list())
        .where((file) => file.name == _name(time))
        .firstOrNull;
    return matching == null ? null : _repository.read(matching);
  }

  Future<void> clear() => _repository.erase();

  static String _name(int time) => 'attempt_$time.jpg';
}
