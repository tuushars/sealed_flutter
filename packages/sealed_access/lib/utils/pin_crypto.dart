import 'dart:convert';

import 'package:cryptography/cryptography.dart';

Future<List<int>> derivePinVerifier((String, List<int>) input) async {
  final (pin, salt) = input;
  final algorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  );
  final key = await algorithm.deriveKey(
    secretKey: SecretKey(utf8.encode(pin)),
    nonce: salt,
  );
  return key.extractBytes();
}
