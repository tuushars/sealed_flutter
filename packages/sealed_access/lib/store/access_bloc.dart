import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/access_repository.dart';

enum AccessStage {
  loading,
  onboarding,
  createPin,
  biometricSetup,
  locked,
  open,
  unavailable,
}

enum AccessAction {
  start,
  beginSetup,
  backToOnboarding,
  createPin,
  skipBiometrics,
  useBiometrics,
  enableBiometrics,
  disableBiometrics,
  unlock,
  setDecoy,
  createRecovery,
  recover,
  erase,
  setIntruderLogging,
  setPhotoCapture,
  clearIntruderLog,
  lock,
}

class AccessEvent {
  const AccessEvent(this.action, [this.pin = '', this.secret = '']);
  final AccessAction action;
  final String pin;
  final String secret;
}

class AccessState {
  const AccessState(
    this.stage, {
    this.busy = false,
    this.biometric = false,
    this.hasRecovery = false,
    this.logFailedPins = false,
    this.captureFailedPins = false,
    this.capturing = false,
    this.retryAt = 0,
    this.recoveryRetryAt = 0,
    this.failedPinTimes = const [],
    this.decoy = false,
    this.recoveryCode,
    this.notice,
    this.result,
    this.error,
  });

  final AccessStage stage;
  final bool busy;
  final bool biometric;
  final bool hasRecovery;
  final bool logFailedPins;
  final bool captureFailedPins;
  final bool capturing;
  final int retryAt;
  final int recoveryRetryAt;
  final List<int> failedPinTimes;
  final bool decoy;
  final String? recoveryCode;
  final String? notice;
  final AccessAction? result;
  final String? error;
}

class AccessBloc extends Bloc<AccessEvent, AccessState> {
  AccessBloc(
    this._repository, {
    required this._eraseVaults,
    this._capturePhoto,
    this._authorizePhotos,
    this._clearPhotos,
  }) : super(const AccessState(AccessStage.loading)) {
    on<AccessEvent>(_handle);
    add(const AccessEvent(AccessAction.start));
  }

  final AccessRepository _repository;
  int get nowMilliseconds => _repository.nowMilliseconds;
  final Future<void> Function() _eraseVaults;
  final Future<void> Function(int, List<int>)? _capturePhoto;
  final Future<bool> Function()? _authorizePhotos;
  final Future<void> Function()? _clearPhotos;

  Future<void> _finishErase() async {
    await _eraseVaults();
    await _repository.store.clearCredentials();
    await _repository.store.clearErasePending();
  }

  int _lockGeneration = 0;
  bool _running = false;

  Future<void> _handle(AccessEvent event, Emitter<AccessState> emit) async {
    final previous = state;
    if (event.action == AccessAction.lock) {
      _lockGeneration++;
      if (previous.stage == AccessStage.open ||
          (previous.stage == AccessStage.biometricSetup && !previous.busy)) {
        emit(
          AccessState(
            AccessStage.locked,
            busy: previous.busy,
            retryAt: previous.retryAt,
            recoveryRetryAt: previous.recoveryRetryAt,
            biometric: previous.biometric,
            hasRecovery: previous.hasRecovery,
          ),
        );
      }
      return;
    }
    if (_running) return;
    if (previous.decoy &&
        (event.action == AccessAction.setDecoy ||
            event.action == AccessAction.createRecovery ||
            event.action == AccessAction.setIntruderLogging ||
            event.action == AccessAction.clearIntruderLog ||
            event.action == AccessAction.setPhotoCapture ||
            event.action == AccessAction.enableBiometrics ||
            event.action == AccessAction.disableBiometrics)) {
      return;
    }
    final expected = switch (event.action) {
      AccessAction.start => {AccessStage.loading, AccessStage.unavailable},
      AccessAction.beginSetup => {AccessStage.onboarding},
      AccessAction.createPin ||
      AccessAction.backToOnboarding => {AccessStage.createPin},
      AccessAction.skipBiometrics => {AccessStage.biometricSetup},
      AccessAction.useBiometrics => {
        AccessStage.biometricSetup,
        AccessStage.locked,
      },
      AccessAction.unlock ||
      AccessAction.recover ||
      AccessAction.erase => {AccessStage.locked},
      AccessAction.setDecoy ||
      AccessAction.createRecovery ||
      AccessAction.setIntruderLogging ||
      AccessAction.clearIntruderLog ||
      AccessAction.setPhotoCapture ||
      AccessAction.enableBiometrics ||
      AccessAction.disableBiometrics => {AccessStage.open},
      AccessAction.lock => <AccessStage>{},
    };
    if (!expected.contains(previous.stage)) return;
    final generation = _lockGeneration;
    _running = true;
    emit(
      AccessState(
        previous.stage,
        busy: true,
        retryAt: previous.retryAt,
        recoveryRetryAt: previous.recoveryRetryAt,
        biometric: previous.biometric,
        hasRecovery: previous.hasRecovery,
        decoy: previous.decoy,
        logFailedPins: previous.logFailedPins,
        captureFailedPins: previous.captureFailedPins,
        failedPinTimes: previous.failedPinTimes,
        result: event.action,
      ),
    );

    void finish(
      AccessStage stage, {
      bool? biometric,
      bool? hasRecovery,
      bool? decoy,
      String? error,
      String? notice,
      String? recoveryCode,
      bool? logFailedPins,
      bool? captureFailedPins,
      int? retryAt,
      int? recoveryRetryAt,
      List<int>? failedPinTimes,
    }) {
      final enabled = biometric ?? previous.biometric;
      final recoveryAvailable = hasRecovery ?? previous.hasRecovery;
      if (generation != _lockGeneration &&
          (stage == AccessStage.open || stage == AccessStage.biometricSetup)) {
        emit(
          AccessState(
            AccessStage.locked,
            retryAt: retryAt ?? previous.retryAt,
            recoveryRetryAt: recoveryRetryAt ?? previous.recoveryRetryAt,
            biometric: enabled,
            hasRecovery: recoveryAvailable,
          ),
        );
        return;
      }
      emit(
        AccessState(
          stage,
          retryAt: retryAt ?? previous.retryAt,
          recoveryRetryAt: recoveryRetryAt ?? previous.recoveryRetryAt,
          biometric: enabled,
          hasRecovery: recoveryAvailable,
          decoy: stage == AccessStage.open && (decoy ?? previous.decoy),
          logFailedPins:
              stage == AccessStage.open &&
              (logFailedPins ?? previous.logFailedPins),
          captureFailedPins:
              stage == AccessStage.open &&
              (captureFailedPins ?? previous.captureFailedPins),
          failedPinTimes: stage == AccessStage.open
              ? (failedPinTimes ?? previous.failedPinTimes)
              : const [],
          error: error,
          notice: notice,
          recoveryCode: recoveryCode,
          result: event.action,
        ),
      );
    }

    var erasing = event.action == AccessAction.erase;
    try {
      switch (event.action) {
        case AccessAction.start:
          if (await _repository.store.isErasePending()) {
            erasing = true;
            await _finishErase();
          }
          final record = await _repository.store.read();
          finish(
            record == null ? AccessStage.onboarding : AccessStage.locked,
            retryAt: record?.retryAt,
            recoveryRetryAt: record?.recoveryRetryAt,
            biometric: record?.biometric ?? false,
            hasRecovery: record?.recoveryVerifier != null,
          );
        case AccessAction.beginSetup:
          finish(AccessStage.createPin);
        case AccessAction.backToOnboarding:
          finish(AccessStage.onboarding);
        case AccessAction.createPin:
          final hasBiometrics = await _repository.store.hasBiometrics().onError(
            (_, _) => false,
          );
          await _repository.create(event.pin);
          finish(
            hasBiometrics ? AccessStage.biometricSetup : AccessStage.open,
            biometric: false,
          );
        case AccessAction.skipBiometrics:
          finish(AccessStage.open, biometric: false);
        case AccessAction.unlock:
          final result = await _repository.verify(
            event.pin,
            onPhotoTrigger: (time, retained) async {
              final capture = _capturePhoto;
              if (capture == null || generation != _lockGeneration) return;
              emit(
                AccessState(
                  AccessStage.locked,
                  busy: true,
                  capturing: true,
                  retryAt: previous.retryAt,
                  recoveryRetryAt: previous.recoveryRetryAt,
                  biometric: previous.biometric,
                  hasRecovery: previous.hasRecovery,
                ),
              );
              await capture(time, retained);
            },
          );
          final log = result.error == null && !result.decoy
              ? await _repository.store.read()
              : null;
          finish(
            result.error == null ? AccessStage.open : AccessStage.locked,
            logFailedPins: log?.logFailedPins,
            captureFailedPins: log?.captureFailedPins,
            failedPinTimes: log?.failedPinTimes,
            retryAt: result.retryAt,
            error: result.retryAt == 0 ? result.error : null,
            decoy: result.decoy,
          );
        case AccessAction.setDecoy:
          final error = await _repository.setDecoyPin(event.pin, event.secret);
          finish(
            AccessStage.open,
            error: error,
            notice: error == null ? 'Alternate PIN saved.' : null,
          );
        case AccessAction.createRecovery:
          final recovery = await _repository.createRecovery(event.pin);
          finish(
            AccessStage.open,
            error: recovery.error,
            recoveryCode: recovery.code,
            hasRecovery: recovery.code != null || previous.hasRecovery,
          );
        case AccessAction.recover:
          final error = await _repository.recover(event.secret, event.pin);
          final record = await _repository.store.read();
          final deadline = record?.recoveryRetryAt ?? 0;
          finish(
            AccessStage.locked,
            retryAt: record?.retryAt,
            recoveryRetryAt: deadline,
            error: deadline > nowMilliseconds ? 'Too many attempts.' : error,
            hasRecovery: error != null && previous.hasRecovery,
            notice: error == null
                ? 'PIN reset. Unlock with your new PIN.'
                : null,
          );
        case AccessAction.setIntruderLogging:
        case AccessAction.clearIntruderLog:
        case AccessAction.setPhotoCapture:
          final changingPhotos = event.action == AccessAction.setPhotoCapture;
          final enablingPhotos = changingPhotos && event.pin == 'enabled';
          if (enablingPhotos &&
              (!previous.logFailedPins ||
                  !((await _authorizePhotos?.call()) ?? false))) {
            finish(
              AccessStage.open,
              error: 'Allow camera access to enable photos.',
            );
            return;
          }
          // A system camera permission prompt can pause and lock the app.
          // Store the approved preference, while finish still respects the lock.
          if (generation != _lockGeneration && !enablingPhotos) {
            finish(AccessStage.open);
            return;
          }
          if (event.action == AccessAction.clearIntruderLog) {
            await _clearPhotos?.call();
          }
          await _repository.updateIntruderLog(
            photos: changingPhotos ? enablingPhotos : null,
            enabled: event.action == AccessAction.setIntruderLogging
                ? event.pin == 'enabled'
                : null,
            clear: event.action == AccessAction.clearIntruderLog,
          );
          final record = (await _repository.store.read())!;
          finish(
            AccessStage.open,
            logFailedPins: record.logFailedPins,
            captureFailedPins: record.captureFailedPins,
            failedPinTimes: record.failedPinTimes,
          );
        case AccessAction.erase:
          await _repository.store.markErasePending();
          await _finishErase();
          finish(
            AccessStage.onboarding,
            biometric: false,
            hasRecovery: false,
            retryAt: 0,
            recoveryRetryAt: 0,
          );
        case AccessAction.enableBiometrics:
          if (!await _repository.store.hasBiometrics()) {
            finish(
              AccessStage.open,
              error: 'Set up Face ID or fingerprint unlock in your device settings first.',
            );
            return;
          }
          if (generation != _lockGeneration) {
            finish(AccessStage.open);
            return;
          }
          if (!await _repository.store.authenticate()) {
            finish(
              AccessStage.open,
              error: 'Biometric verification did not complete.',
            );
            return;
          }
          if (generation != _lockGeneration) {
            finish(AccessStage.open);
            return;
          }
          await _repository.setBiometrics(true);
          finish(AccessStage.open, biometric: true);
        case AccessAction.disableBiometrics:
          await _repository.setBiometrics(false);
          finish(AccessStage.open, biometric: false);
        case AccessAction.useBiometrics:
          final enrolling = previous.stage == AccessStage.biometricSetup;
          if ((!enrolling && !previous.biometric) ||
              !await _repository.store.authenticate()) {
            finish(
              previous.stage,
              error: 'Biometric verification did not complete.',
            );
            return;
          }
          if (generation != _lockGeneration) {
            finish(previous.stage);
            return;
          }
          final record = await _repository.completeBiometricUnlock();
          finish(
            AccessStage.open,
            biometric: true,
            retryAt: record.retryAt,
            recoveryRetryAt: record.recoveryRetryAt,
            logFailedPins: record.logFailedPins,
            captureFailedPins: record.captureFailedPins,
            failedPinTimes: record.failedPinTimes,
          );

        case AccessAction.lock:
          break;
      }
    } catch (_) {
      finish(
        (event.action == AccessAction.start ||
                event.action == AccessAction.erase)
            ? AccessStage.unavailable
            : previous.stage,
        error:
            (event.action == AccessAction.useBiometrics ||
                event.action == AccessAction.enableBiometrics)
            ? 'Biometrics are unavailable. You can use your PIN.'
            : erasing
            ? 'Sealed couldn’t finish erasing the vault. Try again to continue.'
            : 'Sealed could not complete this action. Try again.',
      );
    } finally {
      _running = false;
    }
  }
}
