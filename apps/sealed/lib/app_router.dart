import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart' show Key;

import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_vault/sealed_vault.dart';

import 'route_pages.dart';

part 'app_router.gr.dart';

@AutoRouterConfig()
class AppRouter extends RootStackRouter {
  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: LaunchRoute.page, path: '/', initial: true),
    AutoRoute(page: OnboardingRoute.page, path: '/onboarding'),
    AutoRoute(page: CreatePinRoute.page, path: '/create-pin'),
    AutoRoute(page: BiometricSetupRoute.page, path: '/biometrics'),
    AutoRoute(page: UnlockRoute.page, path: '/unlock'),
    AutoRoute(page: VaultRoute.page, path: '/vault'),
    AutoRoute(page: PasswordsRoute.page, path: '/passwords'),
    AutoRoute(page: PasswordEditorRoute.page, path: '/password-editor'),
    AutoRoute(page: NotesRoute.page, path: '/notes'),
    AutoRoute(page: NoteEditorRoute.page, path: '/note-editor'),
    AutoRoute(page: VaultsRoute.page, path: '/vaults'),
    AutoRoute(page: PrivacySettingsRoute.page, path: '/privacy'),
    AutoRoute(page: AppIconRoute.page, path: '/app-icon'),
    AutoRoute(page: ResetPinRoute.page, path: '/reset-pin'),
    AutoRoute(page: VaultViewerRoute.page, path: '/viewer'),
  ];

  PageRouteInfo routeFor(AccessStage stage) => switch (stage) {
    AccessStage.loading || AccessStage.unavailable => const LaunchRoute(),
    AccessStage.onboarding => const OnboardingRoute(),
    AccessStage.createPin => const CreatePinRoute(),
    AccessStage.biometricSetup => const BiometricSetupRoute(),
    AccessStage.locked => const UnlockRoute(),
    AccessStage.open => const VaultRoute(),
  };
}
