import 'dart:typed_data';
import 'dart:ui' show AppLifecycleState;

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_flutter/main.dart';
import 'package:sealed_vault/sealed_vault.dart';

class MemoryAccessStore implements AccessStore {
  AccessRecord? record;
  bool available = false;
  bool authenticated = false;
  bool erasePending = false;

  @override
  Future<bool> isErasePending() async => erasePending;

  @override
  Future<void> markErasePending() async => erasePending = true;

  @override
  Future<void> clearCredentials() async => record = null;

  @override
  Future<void> clearErasePending() async => erasePending = false;

  @override
  Future<AccessRecord?> read() async => record;

  @override
  Future<void> write(AccessRecord record) async => this.record = record;

  @override
  Future<bool> hasBiometrics() async => available;

  @override
  Future<bool> authenticate() async => authenticated;
}

class MemoryVaultRepository implements VaultRepository {
  final items = <VaultItem>[];
  final payloads = <String, Uint8List>{};
  int erases = 0;
  bool failErase = false;

  @override
  Future<void> erase() async {
    if (failErase) throw StateError('Test storage unavailable');
    erases++;
    items.clear();
    payloads.clear();
  }

  @override
  Future<List<VaultItem>> list() async => [...items];

  @override
  Future<VaultItem> addFile(VaultSource source) async {
    final bytes = await source.file.readAsBytes();
    final item = VaultItem(
      id: source.name,
      name: source.name,
      size: bytes.length,
      addedAt: DateTime(2026),
      kind: VaultKind.extensions[source.name.split('.').last]!,
    );
    items.add(item);
    payloads[item.id] = bytes;
    return item;
  }

  @override
  Future<Uint8List> read(VaultItem item) async => payloads[item.id]!;

  @override
  Future<Uint8List?> thumbnail(VaultItem item) async => null;

  @override
  Future<void> delete(VaultItem item) async {
    items.remove(item);
    payloads.remove(item.id);
  }
}

void main() {
  testWidgets('first launch opens onboarding', (tester) async {
    await tester.pumpWidget(
      SealedApp(repository: AccessRepository(MemoryAccessStore())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your files never leave your device'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Set Up Your Vault'));
    await tester.tap(find.text('Set Up Your Vault'));
    await tester.pumpAndSettle();

    for (final digit in '123456654321'.split('')) {
      await tester.ensureVisible(find.text(digit));
      await tester.tap(find.text(digit));
      await tester.pumpAndSettle();
    }
    expect(find.text('PINs must match.'), findsOneWidget);
  });

  testWidgets('returning users start locked and can re-lock after biometrics', (
    tester,
  ) async {
    final store = MemoryAccessStore()
      ..record = const AccessRecord(salt: '', verifier: '', biometric: true)
      ..available = true
      ..authenticated = true;
    await tester.pumpWidget(
      SealedApp(
        repository: AccessRepository(store),
        vaultRepository: MemoryVaultRepository(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsOneWidget);
    await tester.ensureVisible(find.bySemanticsLabel('Use biometrics'));
    await tester.tap(find.bySemanticsLabel('Use biometrics'));
    await tester.pumpAndSettle();
    expect(find.text('Your vault is empty'), findsOneWidget);

    await tester.tap(find.byTooltip('Lock vault'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsOneWidget);
    await tester.ensureVisible(find.bySemanticsLabel('Use biometrics'));
    await tester.tap(find.bySemanticsLabel('Use biometrics'));
    await tester.pumpAndSettle();
    expect(find.text('Your vault is empty'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsOneWidget);
    expect(find.text('Your vault is empty'), findsNothing);
  });

  testWidgets('imported text can be viewed and deleted from the gallery', (
    tester,
  ) async {
    final store = MemoryAccessStore()
      ..record = const AccessRecord(salt: '', verifier: '', biometric: true)
      ..authenticated = true;
    final vault = MemoryVaultRepository();
    final file = VaultSource(
      XFile.fromData(Uint8List.fromList('Secret note'.codeUnits)),
      'note.txt',
    );
    await tester.pumpWidget(
      SealedApp(
        repository: AccessRepository(store),
        vaultRepository: vault,
        picker: (source) async {
          expect(source, VaultImportSource.files);
          return VaultSelection([file]);
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.bySemanticsLabel('Use biometrics'));
    await tester.tap(find.bySemanticsLabel('Use biometrics'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Import files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse files'));
    await tester.pumpAndSettle();
    expect(find.text('note.txt'), findsOneWidget);
    await tester.tap(find.text('Photos'));
    await tester.pumpAndSettle();
    expect(find.text('note.txt'), findsNothing);
    await tester.tap(find.text('Documents'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('note.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Secret note'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Secret note'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('note.txt'), findsNothing);
    expect(vault.items, isEmpty);
  });

  testWidgets(
    'Gallery and Camera use the vault import flow, including cancellation',
    (tester) async {
      final access = MemoryAccessStore()
        ..record = const AccessRecord(salt: '', verifier: '', biometric: true)
        ..authenticated = true;
      final vault = MemoryVaultRepository();
      final pickedSources = <VaultImportSource>[];
      VaultSource fixture(String name) =>
          VaultSource(XFile.fromData(Uint8List.fromList([1, 2, 3])), name);

      await tester.pumpWidget(
        SealedApp(
          repository: AccessRepository(access),
          vaultRepository: vault,
          picker: (source) async {
            pickedSources.add(source);
            return switch (source) {
              VaultImportSource.gallery => VaultSelection([
                fixture('gallery.jpg'),
                fixture('clip.mp4'),
              ]),
              VaultImportSource.camera when pickedSources.length == 3 =>
                VaultSelection([fixture('camera.jpg')]),
              _ => const VaultSelection([]),
            };
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel('Use biometrics'));
      await tester.tap(find.bySemanticsLabel('Use biometrics'));
      await tester.pumpAndSettle();

      Future<void> select(String label) async {
        await tester.tap(find.byTooltip('Import files'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await select('Gallery');
      expect(vault.items.map((item) => item.name), ['gallery.jpg', 'clip.mp4']);
      await select('Camera');
      expect(vault.items, hasLength(2));
      await select('Camera');
      expect(vault.items.map((item) => item.name), [
        'gallery.jpg',
        'clip.mp4',
        'camera.jpg',
      ]);
      expect(pickedSources, [
        VaultImportSource.gallery,
        VaultImportSource.camera,
        VaultImportSource.camera,
      ]);
    },
  );

  for (final hasRecovery in [false, true]) {
    testWidgets(
      'Forgot PIN warns and confirms erase when code is ${hasRecovery ? 'lost' : 'missing'}',
      (tester) async {
        final access = MemoryAccessStore()
          ..record = AccessRecord(
            salt: '',
            verifier: '',
            recoveryVerifier: hasRecovery ? 'configured' : null,
          );
        final mainVault = MemoryVaultRepository();
        final decoy = MemoryVaultRepository();
        for (final vault in [mainVault, decoy]) {
          await vault.addFile(
            VaultSource(XFile.fromData(Uint8List.fromList([1])), 'keep.txt'),
          );
        }
        await tester.pumpWidget(
          SealedApp(
            repository: AccessRepository(access),
            vaultRepository: mainVault,
            decoyRepository: decoy,
            clearTemporaryFiles: () async {},
          ),
        );
        await tester.pumpAndSettle();
        final forgot = find.text('Forgot PIN?');
        await tester.ensureVisible(forgot);
        await tester.tap(forgot);
        await tester.pumpAndSettle();
        expect(
          find.text('Recovery key'),
          hasRecovery ? findsOneWidget : findsNothing,
        );
        final erase = find.text(
          hasRecovery
              ? 'I lost my recovery code'
              : 'Erase vault and start over',
        );
        await tester.ensureVisible(erase);
        await tester.tap(erase);
        await tester.pumpAndSettle();
        expect(find.text('Permanently erase Sealed?'), findsOneWidget);
        await tester.tap(find.text('Erase all vault data'));
        await tester.pumpAndSettle();
        expect(mainVault.items, hasLength(1));
        expect(decoy.items, hasLength(1));
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(access.record, isNotNull);
        expect(access.erasePending, isFalse);
        await tester.ensureVisible(erase);
        await tester.tap(erase);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).last, 'ERASE');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Erase all vault data'));
        await tester.pumpAndSettle();
        expect(mainVault.items, isEmpty);
        expect(decoy.items, isEmpty);
        expect(access.record, isNull);
        expect(access.erasePending, isFalse);
        expect(find.text('Your files never leave your device'), findsOneWidget);
      },
    );
  }

  testWidgets('interrupted erase retries before unlocking or onboarding', (
    tester,
  ) async {
    final access = MemoryAccessStore()
      ..record = const AccessRecord(salt: '', verifier: '')
      ..erasePending = true;
    final primary = MemoryVaultRepository()..failErase = true;
    final decoy = MemoryVaultRepository();
    await tester.pumpWidget(
      SealedApp(
        repository: AccessRepository(access),
        vaultRepository: primary,
        decoyRepository: decoy,
        clearTemporaryFiles: () async {},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsNothing);
    expect(access.record, isNotNull);
    expect(access.erasePending, isTrue);
    primary.failErase = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(primary.erases, 1);
    expect(decoy.erases, 2);
    expect(access.record, isNull);
    expect(access.erasePending, isFalse);
    expect(find.text('Your files never leave your device'), findsOneWidget);
  });

  test('alternate unlock and one-time PIN recovery preserve independent credentials', () async {
    final store = MemoryAccessStore();
    final repository = AccessRepository(store);
    await repository.create('123456');
    expect(await repository.setDecoyPin('123456', '123456'), isNotNull);
    expect(await repository.setDecoyPin('123456', '123457'), isNull);
    expect(await repository.verify('123457'), (error: null, decoy: true));
    expect(
      (await repository.verify('123457', primaryOnly: true)).error,
      'Incorrect PIN.',
    );

    final previous = await repository.createRecovery('123456');
    store
      ..record = store.record!.copyWith(biometric: true)
      ..authenticated = true;
    final bloc = AccessBloc(
      repository,
      eraseVaults: () async => fail('Recovery should preserve files'),
    );
    addTearDown(bloc.close);
    expect(
      (await bloc.stream.firstWhere(
        (state) => state.stage == AccessStage.locked,
      )).hasRecovery,
      isTrue,
    );
    Future<AccessState> dispatch(
      AccessEvent event,
      bool Function(AccessState) done,
    ) {
      final state = bloc.stream.firstWhere(done);
      bloc.add(event);
      return state;
    }

    await dispatch(
      const AccessEvent(AccessAction.useBiometrics),
      (state) => state.stage == AccessStage.open,
    );
    final recovery = await dispatch(
      const AccessEvent(AccessAction.createRecovery, '123456'),
      (state) => !state.busy && state.result == AccessAction.createRecovery,
    );
    expect(recovery.hasRecovery, isTrue);
    expect(
      recovery.recoveryCode,
      matches(RegExp(r'^[a-f0-9]{8}(-[a-f0-9]{8}){3}$')),
    );
    expect(
      await repository.recover(previous.code!, '234567'),
      'Recovery code is invalid.',
    );
    expect(
      await repository.recover(recovery.recoveryCode!, '123457'),
      'Choose a different PIN.',
    );
    await dispatch(
      const AccessEvent(AccessAction.lock),
      (state) => state.stage == AccessStage.locked,
    );
    final reset = await dispatch(
      AccessEvent(
        AccessAction.recover,
        '234567',
        recovery.recoveryCode!.toUpperCase(),
      ),
      (state) => !state.busy && state.result == AccessAction.recover,
    );
    expect(reset.error, isNull);
    expect(reset.stage, AccessStage.locked);
    expect(reset.hasRecovery, isFalse);
    expect(
      await repository.recover(recovery.recoveryCode!, '345678'),
      'No recovery code was set up.',
    );
    expect(await repository.verify('234567'), (error: null, decoy: false));
    expect(await repository.verify('123457'), (error: null, decoy: true));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'PIN verification persists a throttle across repository restarts',
    () async {
      final store = MemoryAccessStore();
      var now = DateTime(2026);
      final repository = AccessRepository(store, now: () => now);
      await repository.create('123456');
      expect(store.record!.verifier, isNot('123456'));
      expect((await repository.verify('123456')).error, isNull);
      for (var attempt = 0; attempt < 4; attempt++) {
        expect((await repository.verify('654321')).error, 'Incorrect PIN.');
      }
      expect((await repository.verify('654321')).error, contains('30s'));

      final restarted = AccessRepository(store, now: () => now);
      expect(
        (await restarted.verify('123456')).error,
        contains('Too many attempts'),
      );
      now = now.add(const Duration(seconds: 30));
      expect((await restarted.verify('123456')).error, isNull);
      expect(store.record!.failures, 0);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
