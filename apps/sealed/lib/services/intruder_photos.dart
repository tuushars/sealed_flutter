import 'dart:developer' as developer;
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
    var step = 'displaying the camera notice';
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!_foreground) return;
      step = 'capturing and saving the security photo';
      if (Platform.isIOS) {
        final bytes = await _permissions.invokeMethod<Uint8List>('capture');
        if (!_foreground || bytes == null || bytes.isEmpty) return;
        await _repository.addFile(
          VaultSource(XFile.fromData(bytes), _name(time)),
        );
      } else {
        await _captureWithPlugin(time);
      }
      final retainedNames = retained.map(_name).toSet();
      for (final photo in await _repository.list()) {
        if (!retainedNames.contains(photo.name)) {
          await _repository.delete(photo);
        }
      }
    } catch (error) {
      // Keep PIN verification independent from hardware and storage failures.
      developer.log(
        'Security photo failed while $step (${error.runtimeType}).',
        name: 'sealed.intruder',
      );
    }
  }

  Future<void> _captureWithPlugin(int time) async {
    if (await _permissions.invokeMethod<bool>('authorized') != true) return;
    if (!_foreground) return;
    final cameras = await availableCameras();
    final front = cameras
        .where((camera) => camera.lensDirection == CameraLensDirection.front)
        .firstOrNull;
    if (front == null) {
      developer.log('Front camera unavailable.', name: 'sealed.intruder');
      return;
    }
    if (!_foreground) return;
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
