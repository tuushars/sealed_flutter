enum VaultRecordKind { password, note }

class VaultRecordSummary {
  const VaultRecordSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.subtitle = '',
  });

  final String id;
  final String title;
  final String subtitle;
  final DateTime updatedAt;

  factory VaultRecordSummary.fromJson(String id, Map<String, dynamic> json) =>
      VaultRecordSummary(
        id: id,
        title: json['title'] as String,
        subtitle: json['subtitle'] as String,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          json['updatedAt'] as int,
          isUtc: true,
        ),
      );
}

abstract interface class VaultRecordStore {
  Future<List<VaultRecordSummary>> listRecords(VaultRecordKind kind);
  Future<Map<String, String>> readRecord(VaultRecordKind kind, String id);
  Future<void> saveRecord(
    VaultRecordKind kind, {
    String? id,
    required String title,
    String subtitle = '',
    required Map<String, String> fields,
  });
  Future<void> deleteRecord(VaultRecordKind kind, String id);
}
