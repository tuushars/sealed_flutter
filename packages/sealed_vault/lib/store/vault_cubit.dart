import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/vault_repository.dart';
import 'vault_item.dart';
import '../services/vault_picker.dart';

class VaultState {
  const VaultState({
    this.items = const [],
    this.busy = true,
    this.notice,
    this.failed = false,
  });

  final List<VaultItem> items;
  final bool busy;
  final String? notice;
  final bool failed;

  VaultState working() => VaultState(items: items);
}

class VaultCubit extends Cubit<VaultState> {
  VaultCubit(this.repository, {VaultSourcePicker? picker})
    : _picker = picker ?? VaultSelection.pick,
      super(const VaultState());

  final VaultRepository repository;
  final VaultSourcePicker _picker;
  Completer<void>? _operation;
  bool _erasing = false;

  Future<void> erase() async {
    _erasing = true;
    try {
      await _operation?.future;
      await repository.erase();
      if (!isClosed) emit(const VaultState(busy: false));
    } finally {
      _erasing = false;
    }
  }

  Future<void> load() => _run(() async {
    final items = await repository.list();
    if (!isClosed) emit(VaultState(items: items, busy: false));
  });

  Future<void> importFrom(VaultImportSource source) => _run(() async {
    final VaultSelection selection;
    try {
      selection = await _picker(source);
    } on VaultPickerException catch (error) {
      if (!isClosed) {
        emit(
          VaultState(items: state.items, busy: false, notice: error.message),
        );
      }
      return;
    }
    try {
      if (isClosed) return;
      if (selection.files.isEmpty && selection.errors.isEmpty) {
        emit(VaultState(items: state.items, busy: false));
        return;
      }
      final items = [...state.items];
      var imported = 0;
      final errors = [...selection.errors];
      for (final file in selection.files) {
        if (isClosed || _erasing) return;
        try {
          items.insert(0, await repository.addFile(file));
          imported++;
        } on VaultException catch (error) {
          errors.add(error.message);
        } catch (_) {
          errors.add('A selected file could not be imported.');
        }
      }
      if (isClosed) return;
      emit(
        VaultState(
          items: items,
          busy: false,
          notice: errors.isEmpty
              ? 'Imported $imported ${imported == 1 ? 'file' : 'files'}.'
              : 'Imported $imported. Skipped ${errors.length}. ${errors.first}',
        ),
      );
    } finally {
      await selection.cleanUp().onError((_, _) {});
    }
  });

  Future<bool> delete(VaultItem item) async {
    var deleted = false;
    await _run(() async {
      await repository.delete(item);
      deleted = true;
      if (!isClosed) {
        emit(
          VaultState(
            items: state.items.where((entry) => entry.id != item.id).toList(),
            busy: false,
            notice: 'Deleted from Sealed.',
          ),
        );
      }
    });
    return deleted;
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_operation != null || _erasing || isClosed) return;
    final operationDone = _operation = Completer<void>();
    emit(state.working());
    try {
      await operation();
    } catch (error) {
      if (!isClosed) {
        emit(
          VaultState(
            items: state.items,
            busy: false,
            failed: true,
            notice: error is VaultException
                ? error.message
                : 'Sealed couldn’t complete that action.',
          ),
        );
      }
    } finally {
      _operation = null;
      operationDone.complete();
    }
  }
}

class VaultSessions {
  const VaultSessions(this.primary, this.decoy);

  final VaultCubit primary;
  final VaultCubit decoy;

  VaultCubit forSession(bool isDecoy) => isDecoy ? decoy : primary;
}
