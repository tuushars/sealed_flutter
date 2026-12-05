import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

const _workerThreshold = 256 * 1024;
final _vaultCipher = AesGcm.with256bits();

Future<Uint8List> sealVaultBytes(
  List<int> bytes,
  SecretKey key,
  String label,
) => _transform(bytes, key, label, encrypt: true);

Future<Uint8List> openVaultBytes(
  Uint8List bytes,
  SecretKey key,
  String label,
) => _transform(bytes, key, label, encrypt: false);

Future<Uint8List> _transform(
  List<int> bytes,
  SecretKey key,
  String label, {
  required bool encrypt,
}) async {
  if (bytes.length < _workerThreshold) {
    return _crypt(bytes, key, label, encrypt);
  }
  return compute(_onWorker, (bytes, await key.extractBytes(), label, encrypt));
}

Future<Uint8List> _onWorker((List<int>, List<int>, String, bool) input) {
  final (bytes, key, label, encrypt) = input;
  return _crypt(bytes, SecretKey(key), label, encrypt);
}

Future<Uint8List> _crypt(
  List<int> bytes,
  SecretKey key,
  String label,
  bool encrypt,
) async {
  final aad = utf8.encode(label);
  if (encrypt) {
    final box = await _vaultCipher.encrypt(bytes, secretKey: key, aad: aad);
    return Uint8List.fromList(box.concatenation());
  }
  final box = SecretBox.fromConcatenation(
    bytes,
    nonceLength: 12,
    macLength: 16,
    copy: false,
  );
  return Uint8List.fromList(
    await _vaultCipher.decrypt(box, secretKey: key, aad: aad),
  );
}
