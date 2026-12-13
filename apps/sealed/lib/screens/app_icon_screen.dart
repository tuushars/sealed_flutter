import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../services/launcher_icon_service.dart';

class AppIconScreen extends StatefulWidget {
  const AppIconScreen({super.key, this.service = const LauncherIconService()});

  final LauncherIconService service;

  @override
  State<AppIconScreen> createState() => _AppIconScreenState();
}

class _AppIconScreenState extends State<AppIconScreen> {
  LauncherIcon? _selected;
  bool _busy = true;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final selected = await widget.service.current();
      if (mounted) setState(() => _selected = selected);
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'App icons are unavailable on this device.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _select(LauncherIcon icon) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await widget.service.select(icon);
      if (mounted) setState(() => _selected = icon);
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Sealed couldn’t change its app icon.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SealedLoadingOverlay(
    busy: _busy,
    semanticsLabel: 'Updating app icon',
    child: Scaffold(
      appBar: AppBar(title: const Text('App Icon')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Choose the icon that appears on your Home Screen.'),
            const SizedBox(height: 16),
            if (_notice case final notice?)
              Semantics(liveRegion: true, child: Text(notice)),
            if (!_busy && _selected == null)
              TextButton(onPressed: _load, child: const Text('Try again')),
            for (final icon in LauncherIcon.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SealedPress(
                  enabled: !_busy && _selected != null && icon != _selected,
                  scale: 0.985,
                  child: Material(
                    color: const Color(0xFF1C2420),
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      enabled: !_busy && _selected != null,
                      selected: icon == _selected,
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          icon.asset,
                          width: 48,
                          height: 48,
                          cacheWidth:
                              (48 * MediaQuery.devicePixelRatioOf(context))
                                  .ceil()
                                  .clamp(48, 512),
                          excludeFromSemantics: true,
                        ),
                      ),
                      title: Text(icon.label),
                      trailing: icon == _selected
                          ? const Icon(Icons.check_circle_outline)
                          : null,
                      onTap: icon == _selected ? null : () => _select(icon),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
