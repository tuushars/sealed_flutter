import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/vault_record_store.dart';

class VaultRecordsState {
  const VaultRecordsState({
    this.entries = const [],
    this.loading = true,
    this.failed = false,
  });

  final List<VaultRecordSummary> entries;
  final bool loading;
  final bool failed;
}

class VaultRecordsCubit extends Cubit<VaultRecordsState> {
  VaultRecordsCubit(this._store, this._kind) : super(const VaultRecordsState());

  final VaultRecordStore _store;
  final VaultRecordKind _kind;
  int _revision = 0;

  Future<void> load() async {
    if (isClosed) return;
    final revision = ++_revision;
    emit(VaultRecordsState(entries: state.entries));
    try {
      final records = await _store.listRecords(_kind);
      if (!isClosed && revision == _revision) {
        emit(VaultRecordsState(entries: records, loading: false));
      }
    } catch (_) {
      if (!isClosed && revision == _revision) {
        emit(
          VaultRecordsState(
            entries: state.entries,
            loading: false,
            failed: true,
          ),
        );
      }
    }
  }
}
