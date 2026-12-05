class AccessRecord {
  const AccessRecord({
    required this.salt,
    required this.verifier,
    this.biometric = false,
    this.failures = 0,
    this.retryAt = 0,
    this.decoySalt,
    this.decoyVerifier,
    this.recoveryVerifier,
    this.recoveryFailures = 0,
    this.recoveryRetryAt = 0,
    this.logFailedPins = false,
    this.captureFailedPins = false,
    this.failedPinTimes = const [],
  });

  factory AccessRecord.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) throw const FormatException('Access record');
    return AccessRecord(
      salt: json['salt'] as String,
      verifier: json['verifier'] as String,
      biometric: json['biometric'] as bool,
      failures: json['failures'] as int,
      retryAt: json['retryAt'] as int,
      decoySalt: json['decoySalt'] as String?,
      decoyVerifier: json['decoyVerifier'] as String?,
      recoveryVerifier: json['recoveryVerifier'] as String?,
      recoveryFailures: json['recoveryFailures'] as int? ?? 0,
      recoveryRetryAt: json['recoveryRetryAt'] as int? ?? 0,
      logFailedPins: json['logFailedPins'] as bool? ?? false,
      captureFailedPins: json['captureFailedPins'] as bool? ?? false,
      failedPinTimes:
          (json['failedPinTimes'] as List<dynamic>?)?.cast<int>() ?? const [],
    );
  }

  final String salt;
  final String verifier;
  final bool biometric;
  final int failures;
  final int retryAt;

  final String? decoySalt;
  final String? decoyVerifier;
  final String? recoveryVerifier;
  final int recoveryFailures;
  final int recoveryRetryAt;
  final bool logFailedPins;
  final bool captureFailedPins;
  final List<int> failedPinTimes;

  AccessRecord copyWith({
    String? salt,
    String? verifier,
    bool? biometric,
    int? failures,
    int? retryAt,
    String? decoySalt,
    String? decoyVerifier,
    String? recoveryVerifier,
    int? recoveryFailures,
    int? recoveryRetryAt,
    bool consumeRecovery = false,
    bool? logFailedPins,
    bool? captureFailedPins,
    List<int>? failedPinTimes,
  }) => AccessRecord(
    salt: salt ?? this.salt,
    verifier: verifier ?? this.verifier,
    biometric: biometric ?? this.biometric,
    failures: failures ?? this.failures,
    retryAt: retryAt ?? this.retryAt,
    decoySalt: decoySalt ?? this.decoySalt,
    decoyVerifier: decoyVerifier ?? this.decoyVerifier,
    recoveryVerifier: consumeRecovery
        ? null
        : recoveryVerifier ?? this.recoveryVerifier,
    recoveryFailures: recoveryFailures ?? this.recoveryFailures,
    recoveryRetryAt: recoveryRetryAt ?? this.recoveryRetryAt,
    logFailedPins: logFailedPins ?? this.logFailedPins,
    captureFailedPins: captureFailedPins ?? this.captureFailedPins,
    failedPinTimes: failedPinTimes ?? this.failedPinTimes,
  );

  Map<String, Object?> toJson() => {
    'version': 1,
    'salt': salt,
    'verifier': verifier,
    'biometric': biometric,
    'failures': failures,
    'retryAt': retryAt,
    'decoySalt': decoySalt,
    'decoyVerifier': decoyVerifier,
    'recoveryVerifier': recoveryVerifier,
    'recoveryFailures': recoveryFailures,
    'recoveryRetryAt': recoveryRetryAt,
    'logFailedPins': logFailedPins,
    'captureFailedPins': captureFailedPins,
    'failedPinTimes': failedPinTimes,
  };
}
