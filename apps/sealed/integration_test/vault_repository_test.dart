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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'stores encrypted copies, isolates catalogs and reopens the vault',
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
      final stored = File(path.join(folder, '${item.id}.sealed'));
      expect(
        utf8.decode(await stored.readAsBytes(), allowMalformed: true),
        isNot(contains(utf8.decode(bytes))),
      );
      expect(
        utf8.decode(
          await File(path.join(folder, 'catalog.sqlite')).readAsBytes(),
          allowMalformed: true,
        ),
        isNot(contains(filename)),
      );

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
      expect((await reopened.list()).single.id, item.id);
      expect(await reopened.read(item), bytes);
      await reopened.delete(item);
      expect(await reopened.list(), isEmpty);
      expect(await stored.exists(), isFalse);
      await reopened.addFile(VaultSource(XFile.fromData(bytes), filename));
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
