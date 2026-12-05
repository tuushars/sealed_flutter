import 'dart:async';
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
import '../utils/vault_cipher.dart';
import 'vault_picker.dart';
import 'vault_record_store.dart';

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

class LocalVaultRepository implements VaultRepository, VaultRecordStore {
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
  static const _recordTable = 'vault_records';
  static const _recordLimit = 128 * 1024;
  final _recordOperations = <Future<void>>{};
  bool _erasing = false;

  static Future<void> _createRecordTable(Database db) => db.execute(
    'CREATE TABLE vault_records (kind TEXT NOT NULL, id TEXT NOT NULL, '
    'summary BLOB NOT NULL, payload BLOB NOT NULL, PRIMARY KEY (kind, id))',
  );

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
    _erasing = true;
    try {
      await Future.wait(_recordOperations);
      await close();
      await _keychain.delete(key: _keyName);
      final support = await getApplicationSupportDirectory();
      final folder = Directory(
        path.join(support.path, 'sealed-vault-v1', realm),
      );
      if (await folder.exists()) await folder.delete(recursive: true);
    } finally {
      _erasing = false;
    }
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
      version: 3,
      onConfigure: (db) => db.rawQuery('PRAGMA secure_delete = ON'),
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE items (id TEXT PRIMARY KEY, metadata BLOB NOT NULL, thumbnail BLOB)',
        );
        await _createRecordTable(db);
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE items ADD COLUMN thumbnail BLOB');
        }
        if (oldVersion < 3) await _createRecordTable(db);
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
      final metadata = await openVaultBytes(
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
    final metadata = await sealVaultBytes(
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
        : await sealVaultBytes(thumbnail, store.key, 'thumbnail:${item.id}');
    final encrypted = await sealVaultBytes(
      content,
      store.key,
      'content:${item.id}',
    );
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
    return openVaultBytes(
      rows.single['thumbnail'] as Uint8List,
      store.key,
      'thumbnail:${item.id}',
    );
  }

  @override
  Future<Uint8List> read(VaultItem item) async {
    final store = await _ready();
    final payload = File(path.join(store.folder.path, '${item.id}.sealed'));
    return openVaultBytes(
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

  Future<T> _recordOperation<T>(Future<T> Function() operation) async {
    if (_erasing) throw const VaultException('The vault is being erased.');
    final completed = Completer<void>();
    _recordOperations.add(completed.future);
    try {
      return await operation();
    } finally {
      _recordOperations.remove(completed.future);
      completed.complete();
    }
  }

  String _recordLabel(VaultRecordKind kind, String id, String part) =>
      'record:${kind.name}:$id:$part';

  @override
  Future<List<VaultRecordSummary>> listRecords(VaultRecordKind kind) =>
      _recordOperation(() async {
        final store = await _ready();
        final rows = await store.database.query(
          _recordTable,
          columns: ['id', 'summary'],
          where: 'kind = ?',
          whereArgs: [kind.name],
        );
        final results = <VaultRecordSummary>[];
        for (final row in rows) {
          final id = row['id'] as String;
          final data = await openVaultBytes(
            row['summary'] as Uint8List,
            store.key,
            _recordLabel(kind, id, 'summary'),
          );
          results.add(
            VaultRecordSummary.fromJson(id, jsonDecode(utf8.decode(data))),
          );
        }
        return results..sort((a, b) {
          final newest = b.updatedAt.compareTo(a.updatedAt);
          return newest == 0 ? a.title.compareTo(b.title) : newest;
        });
      });

  @override
  Future<Map<String, String>> readRecord(VaultRecordKind kind, String id) =>
      _recordOperation(() async {
        final store = await _ready();
        final rows = await store.database.query(
          _recordTable,
          columns: ['payload'],
          where: 'kind = ? AND id = ?',
          whereArgs: [kind.name, id],
        );
        if (rows.isEmpty) {
          throw const VaultException('This entry is no longer available.');
        }
        final data = await openVaultBytes(
          rows.single['payload'] as Uint8List,
          store.key,
          _recordLabel(kind, id, 'payload'),
        );
        return Map<String, String>.from(jsonDecode(utf8.decode(data)) as Map);
      });

  @override
  Future<void> saveRecord(
    VaultRecordKind kind, {
    String? id,
    required String title,
    String subtitle = '',
    required Map<String, String> fields,
  }) => _recordOperation(() async {
    if (title.trim().isEmpty) throw const VaultException('Enter a title.');
    final recordId = id ?? const Uuid().v4();
    final content = utf8.encode(jsonEncode(fields));
    final summary = utf8.encode(
      jsonEncode({
        'title': title.trim(),
        'subtitle': subtitle.trim(),
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      }),
    );
    if (content.length + summary.length > _recordLimit) {
      throw const VaultException('This entry is too large to save.');
    }
    final store = await _ready();
    final values = {
      'summary': await sealVaultBytes(
        summary,
        store.key,
        _recordLabel(kind, recordId, 'summary'),
      ),
      'payload': await sealVaultBytes(
        content,
        store.key,
        _recordLabel(kind, recordId, 'payload'),
      ),
    };
    if (id == null) {
      await store.database.insert(_recordTable, {
        'kind': kind.name,
        'id': recordId,
        ...values,
      });
      return;
    }
    final updated = await store.database.update(
      _recordTable,
      values,
      where: 'kind = ? AND id = ?',
      whereArgs: [kind.name, id],
    );
    if (updated == 0) {
      throw const VaultException('This entry is no longer available.');
    }
  });

  @override
  Future<void> deleteRecord(VaultRecordKind kind, String id) =>
      _recordOperation(() async {
        final store = await _ready();
        await store.database.delete(
          _recordTable,
          where: 'kind = ? AND id = ?',
          whereArgs: [kind.name, id],
        );
      });
}
