import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../store/vault_item.dart';
import 'vault_picker.dart';

class VaultException implements Exception {
  const VaultException(this.message);

  final String message;
}

abstract interface class VaultRepository {
  Future<List<VaultItem>> list();
  Future<VaultItem> addFile(VaultSource source);
  Future<Uint8List> read(VaultItem item);
  Future<Uint8List?> thumbnail(VaultItem item);
  Future<void> delete(VaultItem item);
  Future<void> erase();
}

class LocalVaultRepository implements VaultRepository {
  LocalVaultRepository({this.realm = 'primary'});

  static const maxBytes = 32 * 1024 * 1024;
  static const _keychain = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  static const _native = MethodChannel('sealed/private_storage');

  final String realm;
  String get _keyName => 'sealed.vault.key.v1.$realm';
  final _cipher = AesGcm.with256bits();

  Future<({Directory folder, Database database, SecretKey key})>? _opening;

  Future<({Directory folder, Database database, SecretKey key})>
  _ready() async {
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  Future<void> close() async {
    final opening = _opening;
    if (opening == null) return;
    final store = await opening;
    await store.database.close();
    if (identical(_opening, opening)) _opening = null;
  }

  @override
  Future<void> erase() async {
    await close();
    await _keychain.delete(key: _keyName);
    final support = await getApplicationSupportDirectory();
    final folder = Directory(path.join(support.path, 'sealed-vault-v1', realm));
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<({Directory folder, Database database, SecretKey key})> _open() async {
    final support = await getApplicationSupportDirectory();
    final root = await Directory(path.join(support.path, 'sealed-vault-v1'))
        .create(recursive: true);
    if (Platform.isIOS) {
      await _native.invokeMethod<void>('excludeFromBackup', root.path);
    }
    final folder = await Directory(path.join(root.path, realm)).create();
    final dbPath = path.join(folder.path, 'catalog.sqlite');
    final encoded = await _keychain.read(key: _keyName);
    if (encoded == null && await File(dbPath).exists()) {
      throw const VaultException(
        'The vault key is unavailable on this device.',
      );
    }
    final SecretKey key;
    if (encoded == null) {
      key = await _cipher.newSecretKey();
      await _keychain.write(
        key: _keyName,
        value: base64Encode(await key.extractBytes()),
      );
    } else {
      key = SecretKey(base64Decode(encoded));
    }
    final database = await openDatabase(
      dbPath,
      version: 2,
      onConfigure: (db) => db.rawQuery('PRAGMA secure_delete = ON'),
      onCreate: (db, _) => db.execute(
        'CREATE TABLE items (id TEXT PRIMARY KEY, metadata BLOB NOT NULL, thumbnail BLOB)',
      ),
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE items ADD COLUMN thumbnail BLOB');
        }
      },
    );
    try {
      final ids = (await database.query(
        'items',
        columns: ['id'],
      )).map((row) => row['id'] as String).toSet();
      await for (final entry in folder.list(followLinks: false)) {
        final name = path.basename(entry.path);
        if (entry is File && name.endsWith('.sealed.deleted')) {
          final id = name.substring(0, name.length - '.sealed.deleted'.length);
          if (ids.contains(id)) {
            await entry.rename(path.join(folder.path, '$id.sealed'));
          } else {
            await entry.delete();
          }
        } else if (entry is File &&
            (name.endsWith('.pending') ||
                (name.endsWith('.sealed') &&
                    !ids.contains(path.basenameWithoutExtension(name))))) {
          await entry.delete();
        }
      }
    } catch (_) {
      await database.close();
      rethrow;
    }
    return (folder: folder, database: database, key: key);
  }

  Future<Uint8List> _seal(List<int> bytes, SecretKey key, String label) async {
    final box = await _cipher.encrypt(
      bytes,
      secretKey: key,
      aad: utf8.encode(label),
    );
    return Uint8List.fromList(box.concatenation());
  }

  Future<Uint8List> _unseal(
    Uint8List bytes,
    SecretKey key,
    String label,
  ) async {
    final box = SecretBox.fromConcatenation(
      bytes,
      nonceLength: 12,
      macLength: 16,
      copy: false,
    );
    return Uint8List.fromList(
      await _cipher.decrypt(box, secretKey: key, aad: utf8.encode(label)),
    );
  }

  @override
  Future<List<VaultItem>> list() async {
    final store = await _ready();
    final rows = await store.database.query(
      'items',
      columns: ['id', 'metadata'],
    );
    final items = <VaultItem>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final metadata = await _unseal(
        row['metadata'] as Uint8List,
        store.key,
        'metadata:$id',
      );
      items.add(VaultItem.fromJson(id, jsonDecode(utf8.decode(metadata))));
    }
    return items
      ..sort((first, second) => second.addedAt.compareTo(first.addedAt));
  }

  @override
  Future<VaultItem> addFile(VaultSource source) async {
    final name = path.basename(source.name);
    final ext = path.extension(name).toLowerCase();
    final kind = ext.isEmpty ? null : VaultKind.extensions[ext.substring(1)];
    if (kind == null) {
      throw const VaultException('This file format is unsupported.');
    }
    if (await source.file.length() > maxBytes) {
      throw const VaultException('This file exceeds the 32 MB limit.');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final block in source.file.openRead()) {
      if (bytes.length + block.length > maxBytes) {
        throw const VaultException('This file exceeds the 32 MB limit.');
      }
      bytes.add(block);
    }
    if (bytes.isEmpty) throw const VaultException('This file is empty.');

    final item = VaultItem(
      id: const Uuid().v4(),
      name: name,
      size: bytes.length,
      addedAt: DateTime.now().toUtc(),
      kind: kind,
    );
    final store = await _ready();
    final metadata = await _seal(
      utf8.encode(jsonEncode(item.toJson())),
      store.key,
      'metadata:${item.id}',
    );
    final content = bytes.takeBytes();
    final thumbnail = kind == VaultKind.photo
        ? await _photoThumbnail(content)
        : null;
    final encryptedThumbnail = thumbnail == null
        ? null
        : await _seal(thumbnail, store.key, 'thumbnail:${item.id}');
    final encrypted = await _seal(content, store.key, 'content:${item.id}');
    final pending = File(path.join(store.folder.path, '${item.id}.pending'));
    final payload = path.join(store.folder.path, '${item.id}.sealed');
    await pending.writeAsBytes(encrypted, flush: true);
    await pending.rename(payload);
    try {
      await store.database.insert('items', {
        'id': item.id,
        'metadata': metadata,
        'thumbnail': encryptedThumbnail,
      });
    } catch (_) {
      await File(payload)
          .delete()
          .onError<FileSystemException>((_, _) => File(payload));
      rethrow;
    }
    return item;
  }

  Future<Uint8List?> _photoThumbnail(Uint8List bytes) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          const limit = 256;
          final wide = descriptor.width >= descriptor.height;
          final codec = await descriptor.instantiateCodec(
            targetWidth: wide && descriptor.width > limit ? limit : null,
            targetHeight: !wide && descriptor.height > limit ? limit : null,
          );
          try {
            final frame = await codec.getNextFrame();
            try {
              final png = await frame.image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              return png?.buffer.asUint8List(
                png.offsetInBytes,
                png.lengthInBytes,
              );
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List?> thumbnail(VaultItem item) async {
    final store = await _ready();
    final rows = await store.database.query(
      'items',
      columns: ['thumbnail'],
      where: 'id = ?',
      whereArgs: [item.id],
    );
    if (rows.isEmpty || rows.single['thumbnail'] == null) return null;
    return _unseal(
      rows.single['thumbnail'] as Uint8List,
      store.key,
      'thumbnail:${item.id}',
    );
  }

  @override
  Future<Uint8List> read(VaultItem item) async {
    final store = await _ready();
    final payload = File(path.join(store.folder.path, '${item.id}.sealed'));
    return _unseal(
      await payload.readAsBytes(),
      store.key,
      'content:${item.id}',
    );
  }

  @override
  Future<void> delete(VaultItem item) async {
    final store = await _ready();
    final payload = File(path.join(store.folder.path, '${item.id}.sealed'));
    // Rename first so an interrupted delete can be rolled back from the catalog.
    final staged = '${payload.path}.deleted';
    if (await payload.exists()) await payload.rename(staged);
    try {
      await store.database.delete(
        'items',
        where: 'id = ?',
        whereArgs: [item.id],
      );
    } catch (_) {
      if (await File(staged).exists()) await File(staged).rename(payload.path);
      rethrow;
    }
    if (await File(staged).exists()) {
      await File(staged)
          .delete()
          .onError<FileSystemException>((_, _) => File(staged));
    }
  }
}
