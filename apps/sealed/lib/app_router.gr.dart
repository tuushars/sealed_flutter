// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

part of 'app_router.dart';

/// generated route for
/// [BiometricSetupPage]
class BiometricSetupRoute extends PageRouteInfo<void> {
  const BiometricSetupRoute({List<PageRouteInfo>? children})
    : super(BiometricSetupRoute.name, initialChildren: children);

  static const String name = 'BiometricSetupRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const BiometricSetupPage();
    },
  );
}

/// generated route for
/// [CreatePinPage]
class CreatePinRoute extends PageRouteInfo<void> {
  const CreatePinRoute({List<PageRouteInfo>? children})
    : super(CreatePinRoute.name, initialChildren: children);

  static const String name = 'CreatePinRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const CreatePinPage();
    },
  );
}

/// generated route for
/// [LaunchPage]
class LaunchRoute extends PageRouteInfo<void> {
  const LaunchRoute({List<PageRouteInfo>? children})
    : super(LaunchRoute.name, initialChildren: children);

  static const String name = 'LaunchRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const LaunchPage();
    },
  );
}

/// generated route for
/// [OnboardingPage]
class OnboardingRoute extends PageRouteInfo<void> {
  const OnboardingRoute({List<PageRouteInfo>? children})
    : super(OnboardingRoute.name, initialChildren: children);

  static const String name = 'OnboardingRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const OnboardingPage();
    },
  );
}

/// generated route for
/// [PrivacySettingsPage]
class PrivacySettingsRoute extends PageRouteInfo<void> {
  const PrivacySettingsRoute({List<PageRouteInfo>? children})
    : super(PrivacySettingsRoute.name, initialChildren: children);

  static const String name = 'PrivacySettingsRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const PrivacySettingsPage();
    },
  );
}

/// generated route for
/// [ResetPinPage]
class ResetPinRoute extends PageRouteInfo<void> {
  const ResetPinRoute({List<PageRouteInfo>? children})
    : super(ResetPinRoute.name, initialChildren: children);

  static const String name = 'ResetPinRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const ResetPinPage();
    },
  );
}

/// generated route for
/// [UnlockPage]
class UnlockRoute extends PageRouteInfo<void> {
  const UnlockRoute({List<PageRouteInfo>? children})
    : super(UnlockRoute.name, initialChildren: children);

  static const String name = 'UnlockRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const UnlockPage();
    },
  );
}

/// generated route for
/// [VaultPage]
class VaultRoute extends PageRouteInfo<void> {
  const VaultRoute({List<PageRouteInfo>? children})
    : super(VaultRoute.name, initialChildren: children);

  static const String name = 'VaultRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const VaultPage();
    },
  );
}

/// generated route for
/// [VaultViewerPage]
class VaultViewerRoute extends PageRouteInfo<VaultViewerRouteArgs> {
  VaultViewerRoute({
    Key? key,
    required VaultItem item,
    List<PageRouteInfo>? children,
  }) : super(
         VaultViewerRoute.name,
         args: VaultViewerRouteArgs(key: key, item: item),
         initialChildren: children,
       );

  static const String name = 'VaultViewerRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<VaultViewerRouteArgs>();
      return VaultViewerPage(key: args.key, item: args.item);
    },
  );
}

class VaultViewerRouteArgs {
  const VaultViewerRouteArgs({this.key, required this.item});

  final Key? key;

  final VaultItem item;

  @override
  String toString() {
    return 'VaultViewerRouteArgs{key: $key, item: $item}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! VaultViewerRouteArgs) return false;
    return key == other.key && item == other.item;
  }

  @override
  int get hashCode => key.hashCode ^ item.hashCode;
}
