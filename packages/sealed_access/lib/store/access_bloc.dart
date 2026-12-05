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
  unlock,
  setDecoy,
  createRecovery,
  recover,
  erase,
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
  final bool decoy;
  final String? recoveryCode;
  final String? notice;
  final AccessAction? result;
  final String? error;
}

class AccessBloc extends Bloc<AccessEvent, AccessState> {
  AccessBloc(this._repository, {required this._eraseVaults})
    : super(const AccessState(AccessStage.loading)) {
    on<AccessEvent>(_handle);
    add(const AccessEvent(AccessAction.start));
  }

  final AccessRepository _repository;
  final Future<void> Function() _eraseVaults;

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
            event.action == AccessAction.createRecovery)) {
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
      AccessAction.createRecovery => {AccessStage.open},
      AccessAction.lock => <AccessStage>{},
    };
    if (!expected.contains(previous.stage)) return;
    final generation = _lockGeneration;
    _running = true;
    emit(
      AccessState(
        previous.stage,
        busy: true,
        biometric: previous.biometric,
        hasRecovery: previous.hasRecovery,
        decoy: previous.decoy,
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
    }) {
      final enabled = biometric ?? previous.biometric;
      final recoveryAvailable = hasRecovery ?? previous.hasRecovery;
      if (generation != _lockGeneration &&
          (stage == AccessStage.open || stage == AccessStage.biometricSetup)) {
        emit(
          AccessState(
            AccessStage.locked,
            biometric: enabled,
            hasRecovery: recoveryAvailable,
          ),
        );
        return;
      }
      emit(
        AccessState(
          stage,
          biometric: enabled,
          hasRecovery: recoveryAvailable,
          decoy: stage == AccessStage.open && (decoy ?? previous.decoy),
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
          final result = await _repository.verify(event.pin);
          finish(
            result.error == null ? AccessStage.open : AccessStage.locked,
            error: result.error,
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
          finish(
            AccessStage.locked,
            error: error,
            hasRecovery: error != null && previous.hasRecovery,
            notice: error == null
                ? 'PIN reset. Unlock with your new PIN.'
                : null,
          );
        case AccessAction.erase:
          await _repository.store.markErasePending();
          await _finishErase();
          finish(AccessStage.onboarding, biometric: false, hasRecovery: false);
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
          if (enrolling) await _repository.enableBiometrics();
          finish(AccessStage.open, biometric: true);
        case AccessAction.lock:
          break;
      }
    } catch (_) {
      finish(
        (event.action == AccessAction.start ||
                event.action == AccessAction.erase)
            ? AccessStage.unavailable
            : previous.stage,
        error: event.action == AccessAction.useBiometrics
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
