import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sealed_vault/sealed_vault.dart';
import 'package:uuid/uuid.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'migrates the vault catalog and keeps files, notes, and passwords encrypted and isolated',
    (_) async {
      final suffix = const Uuid().v4();
      final realm = 'test-$suffix';
      final otherRealm = 'test-decoy-$suffix';
      final primary = LocalVaultRepository(realm: realm);
      final decoy = LocalVaultRepository(realm: otherRealm);
      final bytes = Uint8List.fromList(
        utf8.encode('A private document canary.'),
      );
      const filename = 'private-canary.txt';

      final item = await primary.addFile(
        VaultSource(XFile.fromData(bytes), filename),
      );
      expect(item.name, filename);
      expect(await primary.read(item), bytes);
      expect(await decoy.list(), isEmpty);

      final support = await getApplicationSupportDirectory();
      final folder = path.join(support.path, 'sealed-vault-v1', realm);
      final catalog = path.join(folder, 'catalog.sqlite');
      final stored = File(path.join(folder, '${item.id}.sealed'));

      // Simulate an existing v2 installation with an encrypted file already in it.
      await primary.close();
      final legacy = await openDatabase(catalog, singleInstance: false);
      await legacy.execute('DROP TABLE vault_records');
      await legacy.setVersion(2);
      await legacy.close();
      expect((await primary.list()).single.id, item.id);

      await primary.saveRecord(
        VaultRecordKind.password,
        title: 'Private login',
        fields: {'title': 'Private login', 'password': 'Password canary 8SMe'},
      );
      await primary.saveRecord(
        VaultRecordKind.note,
        title: 'Private note',
        subtitle: 'Note canary 6KP7',
        fields: {'title': 'Private note', 'body': 'Note canary 6KP7'},
      );
      final passwordId = (await primary.listRecords(VaultRecordKind.password))
          .single
          .id;
      final noteId = (await primary.listRecords(VaultRecordKind.note))
          .single
          .id;
      expect(await decoy.listRecords(VaultRecordKind.password), isEmpty);
      expect(await decoy.listRecords(VaultRecordKind.note), isEmpty);
      await expectLater(
        primary.readRecord(VaultRecordKind.note, passwordId),
        throwsA(isA<VaultException>()),
      );

      expect(
        utf8.decode(await stored.readAsBytes(), allowMalformed: true),
        isNot(contains(utf8.decode(bytes))),
      );
      expect(
        utf8.decode(await File(catalog).readAsBytes(), allowMalformed: true),
        isNot(contains(filename)),
      );

      final rawCatalog = utf8.decode(
        await File(catalog).readAsBytes(),
        allowMalformed: true,
      );
      for (final secret in [
        'Private login',
        'Private note',
        'Password canary 8SMe',
        'Note canary 6KP7',
      ]) {
        expect(rawCatalog, isNot(contains(secret)));
      }

      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
          .drawPaint(ui.Paint()..color = const ui.Color(0xff35c58b));
      final picture = recorder.endRecording();
      final image = await picture.toImage(8, 8);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      image.dispose();
      picture.dispose();
      final photo = await primary.addFile(
        VaultSource(
          XFile.fromData(
            png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          ),
          'sample.png',
        ),
      );
      expect(await primary.thumbnail(photo), isNotEmpty);
      await primary.delete(photo);

      await primary.close();
      await stored.rename('${stored.path}.deleted');
      final reopened = LocalVaultRepository(realm: realm);
      expect(
        (await reopened.readRecord(
          VaultRecordKind.password,
          passwordId,
        ))['password'],
        'Password canary 8SMe',
      );
      expect(
        (await reopened.readRecord(VaultRecordKind.note, noteId))['body'],
        'Note canary 6KP7',
      );
      expect(
        (await reopened.listRecords(VaultRecordKind.note)).single.subtitle,
        'Note canary 6KP7',
      );
      await reopened.saveRecord(
        VaultRecordKind.note,
        id: noteId,
        title: 'Changed note',
        fields: {'title': 'Changed note', 'body': 'New value'},
      );
      expect(
        (await reopened.listRecords(VaultRecordKind.note)).single.title,
        'Changed note',
      );
      await reopened.deleteRecord(VaultRecordKind.note, noteId);
      expect(await reopened.listRecords(VaultRecordKind.note), isEmpty);
      expect((await reopened.list()).single.id, item.id);
      expect(await reopened.read(item), bytes);
      await reopened.delete(item);
      expect(await reopened.list(), isEmpty);
      expect(await stored.exists(), isFalse);
      final large = Uint8List(320 * 1024)..fillRange(0, 320 * 1024, 145);
      final largeItem = await reopened.addFile(
        VaultSource(XFile.fromData(large), 'large.txt'),
      );
      expect(await reopened.read(largeItem), large);
      await decoy.addFile(VaultSource(XFile.fromData(bytes), 'decoy.txt'));
      await reopened.erase();
      await reopened.erase();
      await decoy.erase();
      expect(await Directory(folder).exists(), isFalse);
      expect(
        await Directory(path.join(support.path, 'sealed-vault-v1', otherRealm))
            .exists(),
        isFalse,
      );
    },
  );
}
