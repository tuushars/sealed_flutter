import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../services/vault_picker.dart';
import '../services/vault_repository.dart';
import 'vault_cubit.dart';

class VaultProfile {
  const VaultProfile(this.id, this.name);

  static const primary = VaultProfile('primary', 'Personal Vault');

  final String id;
  final String name;
}

abstract interface class VaultDirectoryStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class DeviceVaultDirectoryStorage implements VaultDirectoryStorage {
  static const _index = 'sealed.vault.directory.v1';
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );

  @override
  Future<String?> read() => _storage.read(key: _index);

  @override
  Future<void> write(String value) => _storage.write(key: _index, value: value);

  @override
  Future<void> clear() => _storage.delete(key: _index);
}

class VaultSessions extends Cubit<VaultProfile> {
  VaultSessions(
    this.primary,
    this.decoy, {
    this.picker,
    VaultDirectoryStorage? directoryStorage,
    VaultRepository Function(String)? repositoryForRealm,
  }) : _repositoryForRealm = repositoryForRealm ?? _localRepository,
       _directoryStorage = directoryStorage ?? DeviceVaultDirectoryStorage(),
       super(VaultProfile.primary);

  static VaultRepository _localRepository(String id) =>
      LocalVaultRepository(realm: id);

  final VaultRepository Function(String) _repositoryForRealm;
  final VaultDirectoryStorage _directoryStorage;
  final VaultCubit primary;
  final VaultCubit decoy;
  final VaultSourcePicker? picker;
  final _additional = <String, VaultCubit>{};
  Future<VaultProfile>? _creating;
  bool _erasing = false;

  VaultCubit _forProfile(VaultProfile profile) =>
      profile.id == VaultProfile.primary.id
      ? primary
      : _additional.putIfAbsent(
          profile.id,
          () => VaultCubit(_repositoryForRealm(profile.id), picker: picker),
        );

  VaultCubit forSession(bool isDecoy) => isDecoy ? decoy : _forProfile(state);

  void select(VaultProfile profile) {
    if (_erasing || isClosed) return;
    emit(profile);
    _forProfile(profile).load();
  }

  void resetSelection() {
    if (!isClosed) emit(VaultProfile.primary);
  }

  Future<List<VaultProfile>> list() async {
    final value = await _directoryStorage.read();
    return [
      VaultProfile.primary,
      if (value != null)
        for (final entry in jsonDecode(value) as List<dynamic>)
          VaultProfile(entry['id'] as String, entry['name'] as String),
    ];
  }

  Future<VaultProfile> create(String name) async {
    if (_erasing || _creating != null) {
      throw const VaultException(
        'Wait for the current vault operation to finish.',
      );
    }
    final operation = _creating = _create(name.trim());
    try {
      return await operation;
    } finally {
      _creating = null;
    }
  }

  Future<VaultProfile> _create(String name) async {
    if (name.isEmpty || name.length > 36) {
      throw const VaultException('Enter a vault name of 1–36 characters.');
    }
    final profiles = await list();
    if (profiles.any(
      (profile) => profile.name.toLowerCase() == name.toLowerCase(),
    )) {
      throw const VaultException('A vault with this name already exists.');
    }
    final created = VaultProfile(const Uuid().v4(), name);
    await _directoryStorage.write(
      jsonEncode([
        for (final profile in [...profiles.skip(1), created])
          {'id': profile.id, 'name': profile.name},
      ]),
    );
    return created;
  }

  Future<void> eraseAll() async {
    _erasing = true;
    try {
      await _creating?.then<void>((_) {}, onError: (Object _, StackTrace _) {});
      final profiles = await list();
      await Future.wait([
        decoy.erase(),
        for (final profile in profiles) _forProfile(profile).erase(),
      ]);
      await _directoryStorage.clear();
      await Future.wait(_additional.values.map((vault) => vault.close()));
      _additional.clear();
      resetSelection();
    } finally {
      _erasing = false;
    }
  }

  @override
  Future<void> close() async {
    await Future.wait([
      primary.close(),
      decoy.close(),
      for (final vault in _additional.values) vault.close(),
    ]);
    await super.close();
  }
}
