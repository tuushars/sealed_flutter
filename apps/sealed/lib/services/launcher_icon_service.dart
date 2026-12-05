import 'package:flutter/services.dart';

enum LauncherIcon {
  sealed('Sealed'),
  calculator('Calculator'),
  health('Health'),
  clock('Clock'),
  calendar('Calendar');

  const LauncherIcon(this.label);

  final String label;

  String get asset => 'assets/app_icons/$name.png';
}

class LauncherIconService {
  const LauncherIconService();

  static const _channel = MethodChannel('sealed/launcher_icon');

  Future<LauncherIcon> current() async {
    final name = await _channel.invokeMethod<String>('current');
    return LauncherIcon.values.firstWhere(
      (icon) => icon.name == name,
      orElse: () => LauncherIcon.sealed,
    );
  }

  Future<void> select(LauncherIcon icon) =>
      _channel.invokeMethod<void>('select', icon.name);
}
