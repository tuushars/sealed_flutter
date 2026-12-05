import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_vault/sealed_vault.dart';

import 'app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _clearTemporaryFiles().onError((_, _) {});
  runApp(SealedApp(repository: AccessRepository(DeviceAccessStore())));
}

Future<void> _clearTemporaryFiles() async {
  await Future.wait([
    PlaybackFile.clearExpired(),
    VaultSelection.clearExpired(),
  ]);
}

const _emerald = Color(0xFF35C58B);
const _obsidian = Color(0xFF101412);
const _surface = Color(0xFF1C2420);

class SealedApp extends StatefulWidget {
  const SealedApp({
    super.key,
    required this.repository,
    this.vaultRepository,
    this.decoyRepository,
    this.picker,
    this.clearTemporaryFiles = VaultSelection.eraseTemporaryCopies,
  });

  final AccessRepository repository;
  final VaultRepository? vaultRepository;
  final VaultRepository? decoyRepository;
  final VaultSourcePicker? picker;
  final Future<void> Function() clearTemporaryFiles;

  @override
  State<SealedApp> createState() => _SealedAppState();
}

class _SealedAppState extends State<SealedApp> {
  final _router = AppRouter();
  late final _bloc = AccessBloc(widget.repository, eraseVaults: _eraseVaults);

  Future<void> _eraseVaults() async {
    await Future.wait([_vaults.primary.erase(), _vaults.decoy.erase()]);
    await widget.clearTemporaryFiles();
  }

  late final _vaults = VaultSessions(
    VaultCubit(
      widget.vaultRepository ?? LocalVaultRepository(),
      picker: widget.picker,
    ),
    VaultCubit(
      widget.decoyRepository ?? LocalVaultRepository(realm: 'decoy'),
      picker: widget.picker,
    ),
  );
  late final AppLifecycleListener _lifecycle;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        setState(() => _covered = state != AppLifecycleState.resumed);
        if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) {
          if (_bloc.state.stage == AccessStage.locked) {
            _router.replaceAll([const UnlockRoute()]);
          }
          _bloc.add(const AccessEvent(AccessAction.lock));
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    _bloc.close();
    _vaults.primary.close();
    _vaults.decoy.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepositoryProvider.value(
    value: _vaults,
    child: BlocProvider.value(
      value: _bloc,
      child: BlocListener<AccessBloc, AccessState>(
        listenWhen: (oldState, newState) => oldState.stage != newState.stage,
        listener: (_, state) {
          if (state.stage == AccessStage.open) {
            _vaults.forSession(state.decoy).load();
          }
          _router.replaceAll([_router.routeFor(state.stage)]);
        },
        child: MaterialApp.router(
          title: 'Sealed',
          debugShowCheckedModeBanner: false,
          routerConfig: _router.config(
            deepLinkBuilder: (_) => DeepLink.defaultPath,
          ),
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Inter',
            brightness: Brightness.dark,
            scaffoldBackgroundColor: _obsidian,
            colorScheme: const ColorScheme.dark(
              primary: _emerald,
              onPrimary: _obsidian,
              surface: _surface,
              onSurface: Color(0xFFF1F5F2),
              onSurfaceVariant: Color(0xFF9CA8A0),
              outlineVariant: Color(0xFF27332C),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            inputDecorationTheme: const InputDecorationTheme(
              filled: true,
              border: OutlineInputBorder(),
            ),
          ),
          builder: (context, child) => Stack(
            fit: StackFit.expand,
            children: [
              ?child,
              if (_covered)
                const ColoredBox(
                  color: _obsidian,
                  child: Center(
                    child: Icon(Icons.lock_outline, color: _emerald, size: 52),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
