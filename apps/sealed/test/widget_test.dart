import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show AppLifecycleState;

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart'
    show MaterialApp, ListTile, SwitchListTile, TextField, TextFormField;
import 'package:sealed_flutter/screens/app_icon_screen.dart';
import 'package:flutter/widgets.dart'
    show CustomPaint, EditableText, PageView, Offset, SliverGrid;
import 'package:sealed_access/sealed_access.dart';
import 'package:sealed_access/widgets/pin_keypad_widgets.dart'
    show PinLockEmblem;
import 'package:sealed_flutter/main.dart';
import 'package:sealed_vault/sealed_vault.dart';
import 'package:sealed_vault/widgets/vault_glass_navigation.dart';

class MemoryAccessStore implements AccessStore {
  AccessRecord? record;
  bool available = false;
  bool authenticated = false;
  int biometricPrompts = 0;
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
  Future<bool> authenticate() async {
    biometricPrompts++;
    return authenticated;
  }
}

class MemoryVaultDirectoryStorage implements VaultDirectoryStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> clear() async => value = null;
}

class MemoryVaultRepository implements VaultRepository, VaultRecordStore {
  final items = <VaultItem>[];
  final payloads = <String, Uint8List>{};
  int erases = 0;
  bool failErase = false;
  bool failNextRead = false;
  int _nextRecord = 0;
  final _records =
      <
        VaultRecordKind,
        Map<String, (VaultRecordSummary, Map<String, String>)>
      >{};

  @override
  Future<List<VaultRecordSummary>> listRecords(VaultRecordKind kind) async =>
      _records[kind]?.values.map((value) => value.$1).toList() ?? [];

  @override
  Future<Map<String, String>> readRecord(
    VaultRecordKind kind,
    String id,
  ) async => _records[kind]![id]!.$2;

  @override
  Future<void> saveRecord(
    VaultRecordKind kind, {
    String? id,
    required String title,
    String subtitle = '',
    required Map<String, String> fields,
  }) async {
    final recordId = id ?? '${_nextRecord++}';
    (_records[kind] ??= {})[recordId] = (
      VaultRecordSummary(
        id: recordId,
        title: title,
        subtitle: subtitle,
        updatedAt: DateTime(2026),
      ),
      Map.of(fields),
    );
  }

  @override
  Future<void> deleteRecord(VaultRecordKind kind, String id) async {
    _records[kind]?.remove(id);
  }

  @override
  Future<void> erase() async {
    if (failErase) throw StateError('Test storage unavailable');
    erases++;
    items.clear();
    payloads.clear();
    _records.clear();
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
  Future<Uint8List> read(VaultItem item) async {
    if (failNextRead) {
      failNextRead = false;
      throw StateError('Temporary read failure');
    }
    return payloads[item.id]!;
  }

  @override
  Future<Uint8List?> thumbnail(VaultItem item) async => null;

  @override
  Future<void> delete(VaultItem item) async {
    items.remove(item);
    payloads.remove(item.id);
  }
}

void main() {
  testWidgets('app icon chooser sends the selected icon to the platform', (
    tester,
  ) async {
    const channel = MethodChannel('sealed/launcher_icon');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? selected;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'current') return 'sealed';
      selected = call.arguments as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: AppIconScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(selected, 'calendar');
    expect(
      tester
          .widget<ListTile>(
            find.ancestor(
              of: find.text('Calendar'),
              matching: find.byType(ListTile),
            ),
          )
          .selected,
      isTrue,
    );
  });

  testWidgets('first launch opens onboarding', (tester) async {
    await tester.pumpWidget(
      SealedApp(repository: AccessRepository(MemoryAccessStore())),
    );
    await tester.pump();
    expect(find.byType(LaunchScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(LaunchScreen), findsOneWidget);
    expect(find.text('Your files never leave your device'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Your files never leave your device'), findsOneWidget);
    expect(find.byType(LaunchScreen), findsNothing);

    final pages = find.byType(PageView);
    await tester.drag(pages, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);
    await tester.drag(pages, const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Step 1 of 3'), findsOneWidget);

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

  testWidgets('reduced motion skips the startup reveal delay', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      SealedApp(repository: AccessRepository(MemoryAccessStore())),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Your files never leave your device'), findsOneWidget);
  });

  testWidgets('PIN lock shackle moves and comes to rest', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PinLockEmblem()));
    await tester.pump();
    final paint = find.descendant(
      of: find.byType(PinLockEmblem),
      matching: find.byType(CustomPaint),
    );
    final open = tester.widget<CustomPaint>(paint).painter!;
    await tester.pump(const Duration(milliseconds: 250));
    final closing = tester.widget<CustomPaint>(paint).painter!;
    expect(closing.shouldRepaint(open), isTrue);
    await tester.pumpAndSettle();
    final closed = tester.widget<CustomPaint>(paint).painter!;
    expect(closed.shouldRepaint(closing), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<CustomPaint>(paint).painter, same(closed));
  });

  testWidgets('typing a PIN digit pulses the centered lock', (tester) async {
    final store = MemoryAccessStore()
      ..record = const AccessRecord(salt: '', verifier: '');
    await tester.pumpWidget(SealedApp(repository: AccessRepository(store)));
    await tester.pumpAndSettle();
    final lock = find.descendant(
      of: find.byType(PinLockEmblem),
      matching: find.byType(CustomPaint),
    );
    final restingWidth = tester.getRect(lock).width;
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(tester.getRect(lock).width, greaterThan(restingWidth));
    expect(find.bySemanticsLabel('1 of 6 PIN digits entered'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.getRect(lock).width, restingWidth);
  });

  testWidgets('PIN cooldown counts down from the stored deadline', (
    tester,
  ) async {
    var now = DateTime(2026);
    final store = MemoryAccessStore()
      ..record = AccessRecord(
        salt: '',
        verifier: '',
        retryAt: now.add(const Duration(seconds: 90)).millisecondsSinceEpoch,
      );
    await tester.pumpWidget(
      SealedApp(
        repository: AccessRepository(store, now: () => now),
        vaultRepository: MemoryVaultRepository(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Too many attempts. Try again in 90s.'), findsOneWidget);
    await tester.tap(find.text('1'));
    expect(find.bySemanticsLabel('0 of 6 PIN digits entered'), findsOneWidget);

    now = now.add(const Duration(seconds: 89));
    await tester.pump(const Duration(seconds: 89));
    expect(find.text('Too many attempts. Try again in 1s.'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Too many attempts'), findsNothing);
    await tester.tap(find.text('1'));
    await tester.pump();
    expect(find.bySemanticsLabel('1 of 6 PIN digits entered'), findsOneWidget);
  });

  test(
    'camera permission approval survives a lock during the prompt',
    () async {
      final store = MemoryAccessStore()
        ..record = const AccessRecord(
          salt: '',
          verifier: '',
          biometric: true,
          logFailedPins: true,
        )
        ..authenticated = true;
      final permission = Completer<bool>();
      final requested = Completer<void>();
      final bloc = AccessBloc(
        AccessRepository(store),
        eraseVaults: () async {},
        authorizePhotos: () {
          requested.complete();
          return permission.future;
        },
      );
      addTearDown(bloc.close);
      await bloc.stream.firstWhere(
        (state) => state.stage == AccessStage.locked,
      );
      final opened = bloc.stream.firstWhere(
        (state) => state.stage == AccessStage.open,
      );
      bloc.add(const AccessEvent(AccessAction.useBiometrics));
      await opened;

      bloc.add(const AccessEvent(AccessAction.setPhotoCapture, 'enabled'));
      await requested.future;
      final locked = bloc.stream.firstWhere(
        (state) => state.stage == AccessStage.locked,
      );
      bloc.add(const AccessEvent(AccessAction.lock));
      await locked;
      final settled = bloc.stream.firstWhere((state) => !state.busy);
      permission.complete(true);
      expect((await settled).stage, AccessStage.locked);
      expect(store.record!.captureFailedPins, isTrue);
    },
  );

  testWidgets('returning users start locked and can re-lock after biometrics', (
    tester,
  ) async {
    final now = DateTime(2026);
    final retryAt = now.add(const Duration(seconds: 30)).millisecondsSinceEpoch;
    final store = MemoryAccessStore()
      ..record = AccessRecord(
        salt: '',
        verifier: '',
        biometric: true,
        failures: 5,
        retryAt: retryAt,
        recoveryRetryAt: retryAt,
        failedPinTimes: const [1, 2, 3, 4, 5],
      )
      ..available = true;
    await tester.pumpWidget(
      SealedApp(
        repository: AccessRepository(store, now: () => now),
        vaultRepository: MemoryVaultRepository(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsOneWidget);
    final biometricKey = find.bySemanticsLabel('Unlock with biometrics');
    final zeroKey = find.text('0');
    expect(tester.getCenter(biometricKey).dy, tester.getCenter(zeroKey).dy);
    expect(
      tester.getCenter(biometricKey).dx,
      lessThan(tester.getCenter(zeroKey).dx),
    );
    await tester.ensureVisible(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsOneWidget);
    expect(store.record!.retryAt, retryAt);
    expect(store.record!.failures, 5);

    store.authenticated = true;
    await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.pumpAndSettle();
    expect(find.text('Your vault is empty'), findsOneWidget);
    expect(store.record!.retryAt, 0);
    expect(store.record!.failures, 0);
    expect(store.record!.recoveryRetryAt, retryAt);
    expect(store.record!.failedPinTimes, [1, 2, 3, 4, 5]);

    await tester.tap(find.byTooltip('Lock vault'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Vault PIN'), findsOneWidget);
    expect(find.textContaining('Too many attempts'), findsNothing);
    await tester.ensureVisible(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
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

  testWidgets(
    'settings verify biometric enrollment and lock exposes the labeled action',
    (tester) async {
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
      final unlock = find.bySemanticsLabel('Unlock with biometrics');
      await tester.ensureVisible(unlock);
      await tester.tap(unlock);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final label = find.text('Biometric unlock');
      final toggle = find.ancestor(
        of: label,
        matching: find.byType(SwitchListTile),
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(store.record!.biometric, isFalse);
      expect(store.biometricPrompts, 1);

      store.available = false;
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Set up Face ID or fingerprint unlock in your device settings first.',
        ),
        findsOneWidget,
      );
      expect(store.biometricPrompts, 1);
      store.available = true;
      store.authenticated = false;
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(store.record!.biometric, isFalse);
      expect(
        find.text('Biometric verification did not complete.'),
        findsOneWidget,
      );

      store.authenticated = true;
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(store.record!.biometric, isTrue);
      await tester.tap(find.byTooltip('Go back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Lock vault'));
      await tester.pumpAndSettle();
      expect(unlock, findsOneWidget);

      store.authenticated = false;
      await tester.ensureVisible(unlock);
      await tester.tap(unlock);
      await tester.pumpAndSettle();
      expect(find.text('Enter Vault PIN'), findsOneWidget);
      expect(find.text('Forgot PIN?'), findsOneWidget);
    },
  );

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
    await tester.ensureVisible(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.pumpAndSettle();
    final navigation = find.byType(VaultGlassNavigation);
    expect(tester.widget<VaultGlassNavigation>(navigation).selectedIndex, 0);
    await tester.tap(
      find.descendant(of: navigation, matching: find.text('Files')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<VaultGlassNavigation>(navigation).selectedIndex, 1);
    await tester.tap(
      find.descendant(of: navigation, matching: find.text('Home')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<VaultGlassNavigation>(navigation).selectedIndex, 0);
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
    vault.failNextRead = true;
    await tester.tap(find.text('note.txt'));
    await tester.pumpAndSettle();
    expect(find.text('This file couldn’t be opened.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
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
      await tester.ensureVisible(
        find.bySemanticsLabel('Unlock with biometrics'),
      );
      await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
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

  testWidgets('create and switch vaults while keeping imports isolated', (
    tester,
  ) async {
    final access = MemoryAccessStore()
      ..record = const AccessRecord(salt: '', verifier: '', biometric: true)
      ..authenticated = true;
    final primary = MemoryVaultRepository();
    final additional = <String, MemoryVaultRepository>{};
    final directory = MemoryVaultDirectoryStorage();
    await tester.pumpWidget(
      SealedApp(
        repository: AccessRepository(access),
        vaultRepository: primary,
        vaultDirectoryStorage: directory,
        repositoryForRealm: (id) =>
            additional.putIfAbsent(id, MemoryVaultRepository.new),
        picker: (_) async => VaultSelection([
          VaultSource(
            XFile.fromData(Uint8List.fromList([1, 2, 3])),
            'travel.txt',
          ),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vaults'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create New Vault'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Travel');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Vault'));
    await tester.pumpAndSettle();
    expect(find.text('Travel'), findsOneWidget);

    await tester.tap(find.byTooltip('Import files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse files'));
    await tester.pumpAndSettle();
    expect(find.text('travel.txt'), findsOneWidget);
    expect(additional.values.single.items.single.name, 'travel.txt');
    expect(primary.items, isEmpty);

    await tester.tap(find.text('Vaults'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personal Vault'));
    await tester.pumpAndSettle();
    expect(find.text('travel.txt'), findsNothing);
    expect(find.text('Your vault is empty'), findsOneWidget);
    expect(directory.value, contains('Travel'));
  });

  testWidgets(
    'passwords and notes can be saved, edited and deleted in the vault',
    (tester) async {
      final access = MemoryAccessStore()
        ..record = const AccessRecord(salt: '', verifier: '', biometric: true)
        ..authenticated = true;
      final vault = MemoryVaultRepository();
      await tester.pumpWidget(
        SealedApp(repository: AccessRepository(access), vaultRepository: vault),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.bySemanticsLabel('Unlock with biometrics'),
      );
      await tester.tap(find.bySemanticsLabel('Unlock with biometrics'));
      await tester.pumpAndSettle();

      Future<void> tap(String label) async {
        final control = find.text(label);
        await tester.ensureVisible(control);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tap('Passwords');
      await tap('New password');
      await tester.enterText(find.byType(TextFormField).at(0), 'Mail account');
      await tester.enterText(find.byType(TextFormField).at(1), 'owner');
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'a private password',
      );
      await tap('Save password');
      await tap('Mail account');
      final password = find.byType(TextField).at(2);
      expect(tester.widget<TextField>(password).obscureText, isTrue);
      await tester.ensureVisible(find.byTooltip('Show password'));
      await tester.tap(find.byTooltip('Show password'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(password).obscureText, isFalse);
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'updated password',
      );
      await tap('Save password');
      final saved = (await vault.listRecords(VaultRecordKind.password)).single;
      expect(
        (await vault.readRecord(
          VaultRecordKind.password,
          saved.id,
        ))['password'],
        'updated password',
      );

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Notes');
      await tap('New note');
      await tester.enterText(find.byType(TextFormField).at(0), 'Travel note');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Private travel plans',
      );
      await tap('Save note');
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.text('Private travel plans'), findsOneWidget);
      await tap('Travel note');
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        'Private travel plans',
      );
      await tester.tap(find.byTooltip('Delete note'));
      await tester.pumpAndSettle();
      await tap('Delete');
      expect(await vault.listRecords(VaultRecordKind.note), isEmpty);
      expect(await vault.listRecords(VaultRecordKind.password), hasLength(1));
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
        final extraVault = MemoryVaultRepository();
        final directory = MemoryVaultDirectoryStorage()
          ..value = '[{"id":"extra","name":"Travel"}]';
        for (final vault in [mainVault, decoy, extraVault]) {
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
            vaultDirectoryStorage: directory,
            repositoryForRealm: (_) => extraVault,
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
        expect(extraVault.items, hasLength(1));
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
        expect(extraVault.items, isEmpty);
        expect(directory.value, isNull);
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
        vaultDirectoryStorage: MemoryVaultDirectoryStorage(),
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
    expect(await repository.verify('123457'), (
      error: null,
      decoy: true,
      retryAt: 0,
    ));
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
    expect(await repository.verify('234567'), (
      error: null,
      decoy: false,
      retryAt: 0,
    ));
    expect(await repository.verify('123457'), (
      error: null,
      decoy: true,
      retryAt: 0,
    ));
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
      expect(store.record!.failedPinTimes, isEmpty);
      await repository.updateIntruderLog(enabled: true, photos: true);
      final captured = <int>[];
      Future<void> capture(int time, List<int> retained) async {
        expect(retained, hasLength(5));
        captured.add(time);
      }

      for (var attempt = 0; attempt < 4; attempt++) {
        expect(
          (await repository.verify('654321', onPhotoTrigger: capture)).error,
          'Incorrect PIN.',
        );
      }
      expect(captured, isEmpty);
      final fifth = await repository.verify('654321', onPhotoTrigger: capture);
      expect(fifth.error, contains('30s'));
      expect(
        fifth.retryAt,
        now.add(const Duration(seconds: 30)).millisecondsSinceEpoch,
      );
      expect(captured, [now.millisecondsSinceEpoch]);

      final restarted = AccessRepository(store, now: () => now);
      expect(
        (await restarted.verify('123456', onPhotoTrigger: capture)).error,
        contains('Too many attempts'),
      );
      expect(captured, hasLength(1));
      now = now.add(const Duration(seconds: 30));
      expect((await restarted.verify('123456')).error, isNull);
      expect(store.record!.failures, 0);
      expect(
        store.record!.failedPinTimes,
        List.filled(5, DateTime(2026).millisecondsSinceEpoch),
      );
      await restarted.updateIntruderLog(clear: true);
      expect(store.record!.failedPinTimes, isEmpty);
      expect(store.record!.logFailedPins, isTrue);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
