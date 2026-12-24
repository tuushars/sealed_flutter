import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_vault/sealed_vault.dart';
import 'package:sealed_ui/sealed_ui.dart';

import 'app_router.dart';
import 'services/intruder_photos.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _clearTemporaryFiles().onError((_, _) {});
  runApp(
    SealedApp(
      repository: AccessRepository(DeviceAccessStore()),
      intruderPhotos: IntruderPhotos(),
    ),
  );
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
    this.vaultDirectoryStorage,
    this.repositoryForRealm,
    this.intruderPhotos,
    this.clearTemporaryFiles = VaultSelection.eraseTemporaryCopies,
  });

  final AccessRepository repository;
  final VaultRepository? vaultRepository;
  final VaultRepository? decoyRepository;
  final VaultSourcePicker? picker;
  final IntruderPhotos? intruderPhotos;
  final VaultDirectoryStorage? vaultDirectoryStorage;
  final VaultRepository Function(String)? repositoryForRealm;
  final Future<void> Function() clearTemporaryFiles;

  @override
  State<SealedApp> createState() => _SealedAppState();
}

class _SealedAppState extends State<SealedApp> with WidgetsBindingObserver {
  final _router = AppRouter();
  late final _bloc = AccessBloc(
    widget.repository,
    eraseVaults: _eraseVaults,
    capturePhoto: widget.intruderPhotos?.capture,
    authorizePhotos: widget.intruderPhotos?.authorize,
    clearPhotos: widget.intruderPhotos?.clear,
  );

  Future<void> _eraseVaults() async {
    await _vaults.eraseAll();
    await widget.intruderPhotos?.clear();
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
    picker: widget.picker,
    directoryStorage: widget.vaultDirectoryStorage,
    repositoryForRealm: widget.repositoryForRealm,
  );
  late final AppLifecycleListener _lifecycle;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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

  bool get _reduceMotion {
    final settings =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    return settings.disableAnimations || settings.reduceMotion;
  }

  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    _router.dispose();
    _bloc.close();
    _vaults.close();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => RepositoryProvider<IntruderPhotos?>.value(
    value: widget.intruderPhotos,
    child: BlocProvider.value(
      value: _vaults,
      child: BlocProvider.value(
        value: _bloc,
        child: BlocListener<AccessBloc, AccessState>(
          listenWhen: (oldState, newState) =>
              oldState.stage != newState.stage &&
              !(newState.result == AccessAction.start &&
                  (newState.stage == AccessStage.onboarding ||
                      newState.stage == AccessStage.locked)),
          listener: (_, state) {
            if (state.stage == AccessStage.open) {
              _vaults.forSession(state.decoy).load();
            } else {
              _vaults.resetSelection();
            }
            _router.replaceAll([_router.routeFor(state.stage)]);
          },
          child: MaterialApp.router(
            title: 'Sealed',
            scrollBehavior: const SealedScrollBehavior(),
            debugShowCheckedModeBanner: false,
            routerConfig: _router.config(
              deepLinkBuilder: (_) => DeepLink.defaultPath,
            ),
            theme: ThemeData(
              useMaterial3: true,
              splashFactory: _reduceMotion
                  ? NoSplash.splashFactory
                  : InkRipple.splashFactory,
              pageTransitionsTheme: _reduceMotion
                  ? const PageTransitionsTheme(
                      builders: {
                        TargetPlatform.android: _InstantPageTransitions(),
                        TargetPlatform.iOS: _InstantPageTransitions(),
                      },
                    )
                  : const PageTransitionsTheme(),
              textButtonTheme: const TextButtonThemeData(style: _controlMotion),
              outlinedButtonTheme: const OutlinedButtonThemeData(
                style: _controlMotion,
              ),
              iconButtonTheme: const IconButtonThemeData(style: _controlMotion),
              elevatedButtonTheme: const ElevatedButtonThemeData(
                style: _controlMotion,
              ),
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
                style: _controlMotion.merge(
                  FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              inputDecorationTheme: const InputDecorationTheme(
                filled: true,
                border: OutlineInputBorder(),
              ),
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations:
                    _reduceMotion || MediaQuery.disableAnimationsOf(context),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (child != null)
                    ExcludeSemantics(excluding: _covered, child: child),
                  if (!_covered)
                    Positioned(
                      top: 0,
                      left: 12,
                      right: 12,
                      child: SafeArea(
                        bottom: false,
                        child: BlocSelector<AccessBloc, AccessState, bool>(
                          selector: (state) => state.capturing,
                          builder: (_, capturing) => capturing
                              ? Material(
                                  color: _surface,
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Semantics(
                                      liveRegion: true,
                                      child: const Text(
                                        'Taking a security photo…',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  if (_covered)
                    const ColoredBox(
                      color: _obsidian,
                      child: Center(
                        child: Icon(
                          Icons.lock_outline,
                          color: _emerald,
                          size: 52,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const _controlMotion = ButtonStyle(
  animationDuration: SealedMotion.pressIn,
  foregroundBuilder: SealedMotion.buttonContent,
);

class _InstantPageTransitions extends PageTransitionsBuilder {
  const _InstantPageTransitions();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
