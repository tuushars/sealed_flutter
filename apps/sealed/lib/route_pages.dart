import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_vault/sealed_vault.dart';

import 'app_router.dart';

@RoutePage()
class LaunchPage extends StatelessWidget {
  const LaunchPage({super.key});

  @override
  Widget build(BuildContext context) => const LaunchScreen();
}

@RoutePage()
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) => const OnboardingScreen();
}

@RoutePage()
class CreatePinPage extends StatelessWidget {
  const CreatePinPage({super.key});

  @override
  Widget build(BuildContext context) => const CreatePinScreen();
}

@RoutePage()
class BiometricSetupPage extends StatelessWidget {
  const BiometricSetupPage({super.key});

  @override
  Widget build(BuildContext context) => const BiometricSetupScreen();
}

@RoutePage()
class UnlockPage extends StatelessWidget {
  const UnlockPage({super.key});

  @override
  Widget build(BuildContext context) => UnlockScreen(
    onForgotPin: () => context.router.push(const ResetPinRoute()),
  );
}

@RoutePage()
class ResetPinPage extends StatelessWidget {
  const ResetPinPage({super.key});

  @override
  Widget build(BuildContext context) =>
      ResetPinScreen(onBack: () => context.router.maybePop());
}

@RoutePage()
class PrivacySettingsPage extends StatelessWidget {
  const PrivacySettingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      PrivacySettingsScreen(onBack: () => context.router.maybePop());
}

@RoutePage()
class VaultPage extends StatelessWidget {
  const VaultPage({super.key});

  @override
  Widget build(BuildContext context) => _VaultSessionPage(
    builder: (access, cubit, decoy, canAccess) => VaultScreen(
      cubit: cubit,
      canAccess: canAccess,
      onLock: () => access.add(const AccessEvent(AccessAction.lock)),
      onOpen: (item) {
        if (canAccess()) context.router.push(VaultViewerRoute(item: item));
      },
      onSettings: decoy
          ? null
          : () {
              if (canAccess()) {
                context.router.push(const PrivacySettingsRoute());
              }
            },
    ),
  );
}

@RoutePage()
class VaultViewerPage extends StatelessWidget {
  const VaultViewerPage({super.key, required this.item});

  final VaultItem item;

  @override
  Widget build(BuildContext context) => _VaultSessionPage(
    builder: (_, cubit, _, canAccess) => VaultViewerScreen(
      item: item,
      cubit: cubit,
      canAccess: canAccess,
      onClose: () => context.router.maybePop(),
    ),
  );
}

class _VaultSessionPage extends StatelessWidget {
  const _VaultSessionPage({required this.builder});

  final Widget Function(
    AccessBloc access,
    VaultCubit cubit,
    bool decoy,
    bool Function() canAccess,
  )
  builder;

  @override
  Widget build(BuildContext context) {
    final session = context.select<AccessBloc, AccessState>(
      (bloc) => bloc.state,
    );
    if (session.stage != AccessStage.open) return const SizedBox.expand();

    final access = context.read<AccessBloc>();
    final cubit = context.read<VaultSessions>().forSession(session.decoy);
    return builder(
      access,
      cubit,
      session.decoy,
      () =>
          access.state.stage == AccessStage.open &&
          access.state.decoy == session.decoy,
    );
  }
}
