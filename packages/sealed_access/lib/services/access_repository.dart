import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../store/access_record.dart';
import '../utils/pin_crypto.dart';

abstract interface class AccessStore {
  Future<AccessRecord?> read();
  Future<void> write(AccessRecord record);
  Future<bool> hasBiometrics();
  Future<bool> authenticate();
  Future<bool> isErasePending();
  Future<void> markErasePending();
  Future<void> clearCredentials();
  Future<void> clearErasePending();
}

class DeviceAccessStore implements AccessStore {
  static const _key = 'sealed.access';
  final _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  final _deviceAuth = LocalAuthentication();

  @override
  Future<AccessRecord?> read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : AccessRecord.fromJson(jsonDecode(value));
  }

  @override
  Future<void> write(AccessRecord record) =>
      _storage.write(key: _key, value: jsonEncode(record.toJson()));

  static const _eraseKey = 'sealed.erase_pending';

  @override
  Future<bool> isErasePending() async =>
      await _storage.read(key: _eraseKey) != null;

  @override
  Future<void> markErasePending() =>
      _storage.write(key: _eraseKey, value: 'true');

  @override
  Future<void> clearCredentials() => _storage.delete(key: _key);

  @override
  Future<void> clearErasePending() => _storage.delete(key: _eraseKey);

  @override
  Future<bool> hasBiometrics() async =>
      (await _deviceAuth.getAvailableBiometrics()).isNotEmpty;

  @override
  Future<bool> authenticate() => _deviceAuth.authenticate(
    localizedReason: 'Verify your identity to open Sealed',
    biometricOnly: true,
  );
}

class AccessRepository {
  AccessRepository(this.store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AccessStore store;
  final DateTime Function() _now;
  int get nowMilliseconds => _now().millisecondsSinceEpoch;

  static bool validPin(String pin) => RegExp(r'^[0-9]{6}$').hasMatch(pin);

  Future<List<int>> _derive(String pin, List<int> salt) =>
      compute(derivePinVerifier, (pin, salt));

  Future<({String salt, String verifier})> _credentials(String pin) async {
    final salt = _randomBytes(16);
    return (
      salt: base64Encode(salt),
      verifier: base64Encode(await _derive(pin, salt)),
    );
  }

  static List<int> _randomBytes(int size) {
    final random = Random.secure();
    return List<int>.generate(size, (_) => random.nextInt(256));
  }

  Future<void> create(String pin) async {
    if (!validPin(pin) || await store.read() != null) {
      throw StateError('Cannot create access record');
    }
    final credentials = await _credentials(pin);
    await store.write(
      AccessRecord(salt: credentials.salt, verifier: credentials.verifier),
    );
  }

  Future<void> setBiometrics(bool enabled) async {
    final record = (await store.read())!;
    await store.write(record.copyWith(biometric: enabled));
  }

  Future<AccessRecord> completeBiometricUnlock() async {
    final record = (await store.read())!;
    final unlocked = record.copyWith(biometric: true, failures: 0, retryAt: 0);
    await store.write(unlocked);
    return unlocked;
  }

  Future<bool> _matchesPin(String pin, String salt, String verifier) async =>
      _equal(await _derive(pin, base64Decode(salt)), base64Decode(verifier));

  static bool _equal(List<int> candidate, List<int> expected) {
    if (expected.length != candidate.length) return false;
    var difference = 0;
    for (var index = 0; index < expected.length; index++) {
      difference |= candidate[index] ^ expected[index];
    }
    return difference == 0;
  }

  int _delay(int failures) => failures < 5 ? 0 : min(300, 30 * (failures - 4));

  int _retryAt(int delay) => delay == 0
      ? 0
      : _now().add(Duration(seconds: delay)).millisecondsSinceEpoch;

  bool _throttled(int timestamp) => timestamp > _now().millisecondsSinceEpoch;

  Future<({String? error, bool decoy, int retryAt})> verify(
    String pin, {
    bool primaryOnly = false,
    Future<void> Function(int time, List<int> retained)? onPhotoTrigger,
  }) async {
    final record = (await store.read())!;
    if (_throttled(record.retryAt)) {
      return (
        error: 'Too many attempts. Try again in a moment.',
        decoy: false,
        retryAt: record.retryAt,
      );
    }
    final primary =
        validPin(pin) && await _matchesPin(pin, record.salt, record.verifier);
    final alternate =
        !primaryOnly &&
        validPin(pin) &&
        record.decoySalt != null &&
        await _matchesPin(pin, record.decoySalt!, record.decoyVerifier!);
    final decoy = !primary && alternate;
    final failures = primary || decoy ? 0 : record.failures + 1;
    final delay = _delay(failures);
    final retryAt = _retryAt(delay);
    final logAttempt =
        record.logFailedPins && !primary && !decoy && !primaryOnly;
    final attemptTime = _now().millisecondsSinceEpoch;
    final retained = logAttempt
        ? [attemptTime, ...record.failedPinTimes.take(49)]
        : record.failedPinTimes;
    await store.write(
      record.copyWith(
        failures: failures,
        retryAt: retryAt,
        failedPinTimes: retained,
      ),
    );
    if (logAttempt && record.captureFailedPins && failures % 5 == 0) {
      await onPhotoTrigger?.call(attemptTime, retained);
    }
    return (
      error: primary || decoy
          ? null
          : delay == 0
          ? 'Incorrect PIN.'
          : 'Too many attempts. Try again in ${delay}s.',
      decoy: decoy,
      retryAt: retryAt,
    );
  }

  Future<void> updateIntruderLog({
    bool? enabled,
    bool? photos,
    bool clear = false,
  }) async {
    final record = (await store.read())!;
    await store.write(
      record.copyWith(
        logFailedPins: enabled,
        captureFailedPins: enabled == false ? false : photos,
        failedPinTimes: clear ? const [] : null,
      ),
    );
  }

  Future<String?> setDecoyPin(String currentPin, String decoyPin) async {
    if (!validPin(decoyPin) || currentPin == decoyPin) {
      return 'Choose a six-digit PIN different from your main PIN.';
    }
    final check = await verify(currentPin, primaryOnly: true);
    if (check.error != null) return check.error;
    final record = (await store.read())!;
    final credential = await _credentials(decoyPin);
    await store.write(
      record.copyWith(
        decoySalt: credential.salt,
        decoyVerifier: credential.verifier,
      ),
    );
    return null;
  }

  Future<({String? error, String? code})> createRecovery(String pin) async {
    final check = await verify(pin, primaryOnly: true);
    if (check.error != null) return (error: check.error, code: null);
    final record = (await store.read())!;
    final code = _randomBytes(16)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    final digest = await Sha256().hash(utf8.encode(code));
    await store.write(
      record.copyWith(
        recoveryVerifier: base64Encode(digest.bytes),
        recoveryFailures: 0,
        recoveryRetryAt: 0,
      ),
    );
    return (
      error: null,
      code: code.replaceAllMapped(
        RegExp(r'.{8}(?!$)'),
        (match) => '${match[0]}-',
      ),
    );
  }

  Future<String?> recover(String input, String newPin) async {
    if (!validPin(newPin)) return 'Enter a six-digit PIN.';
    final record = (await store.read())!;
    if (_throttled(record.recoveryRetryAt)) {
      return 'Too many attempts. Try again in a moment.';
    }
    final expected = record.recoveryVerifier;
    if (expected == null) return 'No recovery code was set up.';
    final code = input.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();
    final digest = await Sha256().hash(utf8.encode(code));
    if (!_equal(digest.bytes, base64Decode(expected))) {
      final failures = record.recoveryFailures + 1;
      final delay = _delay(failures);
      await store.write(
        record.copyWith(
          recoveryFailures: failures,
          recoveryRetryAt: _retryAt(delay),
        ),
      );
      return delay == 0
          ? 'Recovery code is invalid.'
          : 'Too many attempts. Try again in ${delay}s.';
    }
    if (record.decoySalt != null &&
        await _matchesPin(newPin, record.decoySalt!, record.decoyVerifier!)) {
      return 'Choose a different PIN.';
    }
    final credential = await _credentials(newPin);
    await store.write(
      record.copyWith(
        salt: credential.salt,
        verifier: credential.verifier,
        failures: 0,
        retryAt: 0,
        recoveryFailures: 0,
        recoveryRetryAt: 0,
        consumeRecovery: true,
      ),
    );
    return null;
  }
}
