import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart'
    show AlertDialog, CircularProgressIndicator, Image, showDialog;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_passwords/sealed_passwords.dart';
import 'package:sealed_notes/sealed_notes.dart';
import 'package:sealed_vault/sealed_vault.dart';
import 'package:sealed_ui/sealed_ui.dart';

import 'app_router.dart';
import 'screens/app_icon_screen.dart';
import 'services/intruder_photos.dart';

@RoutePage()
class LaunchPage extends StatelessWidget {
  const LaunchPage({super.key});

  @override
  Widget build(BuildContext context) => LaunchScreen(
    onReady: (stage) => context.router.replaceAll([
      if (stage == AccessStage.onboarding)
        const OnboardingRoute()
      else
        const UnlockRoute(),
    ]),
  );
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
  Widget build(BuildContext context) => PrivacySettingsScreen(
    onBack: () => context.router.maybePop(),
    onAppIcon: () => context.router.push(const AppIconRoute()),
    onAttemptPhoto: context.read<IntruderPhotos?>() == null
        ? null
        : (time) {
            final access = context.read<AccessBloc>();
            if (access.state.stage != AccessStage.open || access.state.decoy) {
              return;
            }
            final photo = context.read<IntruderPhotos?>()!.read(time);
            showDialog<void>(
              context: context,
              animationStyle: SealedMotion.overlay(context),
              builder: (dialog) => BlocBuilder<AccessBloc, AccessState>(
                builder: (_, state) {
                  if (state.stage != AccessStage.open || state.decoy) {
                    return const SizedBox.shrink();
                  }
                  return AlertDialog(
                    title: const Text('Failed PIN attempt'),
                    content: FutureBuilder(
                      future: photo,
                      builder: (_, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return const Text('The photo is unavailable.');
                        }
                        final data = snapshot.data;
                        return data == null
                            ? const Text('No photo was saved for this attempt.')
                            : _AttemptPhoto(image: Image.memory(data));
                      },
                    ),
                  );
                },
              ),
            );
          },
  );
}

@RoutePage()
class AppIconPage extends StatelessWidget {
  const AppIconPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccessBloc>().state;
    return state.stage == AccessStage.open && !state.decoy
        ? const AppIconScreen()
        : const SizedBox.expand();
  }
}

@RoutePage()
class VaultPage extends StatelessWidget {
  const VaultPage({super.key});

  @override
  Widget build(BuildContext context) => _VaultSessionPage(
    builder: (access, cubit, decoy, profile, canAccess) => VaultScreen(
      cubit: cubit,
      name: decoy ? VaultProfile.primary.name : profile.name,
      onVaults: decoy
          ? null
          : () {
              if (canAccess()) context.router.push(const VaultsRoute());
            },
      onPasswords: cubit.repository is VaultRecordStore
          ? () {
              if (canAccess()) context.router.push(const PasswordsRoute());
            }
          : null,
      onNotes: cubit.repository is VaultRecordStore
          ? () {
              if (canAccess()) context.router.push(const NotesRoute());
            }
          : null,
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
class VaultsPage extends StatelessWidget {
  const VaultsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final access = context.watch<AccessBloc>();
    bool canAccess() =>
        access.state.stage == AccessStage.open && !access.state.decoy;
    if (!canAccess()) return const SizedBox.expand();
    final sessions = context.read<VaultSessions>();
    return VaultsScreen(
      sessions: sessions,
      canAccess: canAccess,
      onSelect: (profile) {
        if (!canAccess()) return;
        sessions.select(profile);
        context.router.maybePop();
      },
    );
  }
}

@RoutePage()
class VaultViewerPage extends StatelessWidget {
  const VaultViewerPage({super.key, required this.item});

  final VaultItem item;

  @override
  Widget build(BuildContext context) => _VaultSessionPage(
    builder: (_, cubit, _, _, canAccess) => VaultViewerScreen(
      item: item,
      cubit: cubit,
      canAccess: canAccess,
      onClose: () => context.router.maybePop(),
    ),
  );
}

@RoutePage()
class PasswordsPage extends StatelessWidget {
  const PasswordsPage({super.key});

  @override
  Widget build(BuildContext context) => _VaultRecordsPage(
    builder: (store, canAccess) => PasswordsScreen(
      store: store,
      onEdit: (id) async => canAccess()
          ? context.router.push<bool>(PasswordEditorRoute(id: id))
          : null,
    ),
  );
}

@RoutePage()
class PasswordEditorPage extends StatelessWidget {
  const PasswordEditorPage({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context) => _VaultRecordsPage(
    builder: (store, canAccess) => PasswordEditorScreen(
      store: store,
      id: id,
      canAccess: canAccess,
      onSaved: () => context.router.maybePop<bool>(true),
    ),
  );
}

@RoutePage()
class NotesPage extends StatelessWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) => _VaultRecordsPage(
    builder: (store, canAccess) => NotesScreen(
      store: store,
      onEdit: (id) async => canAccess()
          ? context.router.push<bool>(NoteEditorRoute(id: id))
          : null,
    ),
  );
}

@RoutePage()
class NoteEditorPage extends StatelessWidget {
  const NoteEditorPage({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context) => _VaultRecordsPage(
    builder: (store, canAccess) => NoteEditorScreen(
      store: store,
      id: id,
      canAccess: canAccess,
      onSaved: () => context.router.maybePop<bool>(true),
    ),
  );
}

class _VaultRecordsPage extends StatelessWidget {
  const _VaultRecordsPage({required this.builder});

  final Widget Function(VaultRecordStore store, bool Function() canAccess)
  builder;

  @override
  Widget build(BuildContext context) => _VaultSessionPage(
    builder: (_, cubit, _, _, canAccess) {
      final repository = cubit.repository;
      return repository is VaultRecordStore
          ? builder(repository as VaultRecordStore, canAccess)
          : const Center(
              child: Text('Private entries are unavailable in this vault.'),
            );
    },
  );
}

class _VaultSessionPage extends StatelessWidget {
  const _VaultSessionPage({required this.builder});

  final Widget Function(
    AccessBloc access,
    VaultCubit cubit,
    bool decoy,
    VaultProfile profile,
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
    final sessions = context.watch<VaultSessions>();
    final profile = sessions.state;
    final cubit = sessions.forSession(session.decoy);
    return builder(
      access,
      cubit,
      session.decoy,
      profile,
      () =>
          access.state.stage == AccessStage.open &&
          access.state.decoy == session.decoy &&
          (session.decoy || sessions.state.id == profile.id),
    );
  }
}

class _AttemptPhoto extends StatefulWidget {
  const _AttemptPhoto({required this.image});
  final Image image;

  @override
  State<_AttemptPhoto> createState() => _AttemptPhotoState();
}

class _AttemptPhotoState extends State<_AttemptPhoto> {
  @override
  void dispose() {
    widget.image.image.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.image;
}
