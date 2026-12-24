import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _pinCrypto = MethodChannel('sealed/pin_crypto');
const _iterations = 600000;

Future<List<int>> derivePinVerifier(String pin, List<int> salt) async {
  try {
    final verifier = await _pinCrypto.invokeMethod<Uint8List>('derive', {
      'pin': pin,
      'salt': Uint8List.fromList(salt),
      'iterations': _iterations,
    });
    if (verifier == null || verifier.length != 32) {
      throw StateError('Invalid PIN verifier from platform');
    }
    return verifier;
  } on MissingPluginException {
    return compute(derivePinVerifierInDart, (pin, salt));
  }
}

Future<List<int>> derivePinVerifierInDart((String, List<int>) input) async {
  final (pin, salt) = input;
  final algorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );
  final key = await algorithm.deriveKey(
    secretKey: SecretKey(utf8.encode(pin)),
    nonce: salt,
  );
  return key.extractBytes();
}
