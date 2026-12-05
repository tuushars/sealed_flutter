import 'package:path/path.dart' as path;

enum VaultKind {
  photo('Photos'),
  video('Videos'),
  document('Documents');

  const VaultKind(this.label);
  final String label;

  static const extensions = {
    'jpg': photo,
    'jpeg': photo,
    'heic': photo,
    'heif': photo,
    'png': photo,
    'gif': photo,
    'webp': photo,
    'mp4': video,
    'mov': video,
    'm4v': video,
    'pdf': document,
    'txt': document,
  };
}

class VaultItem {
  const VaultItem({
    required this.id,
    required this.name,
    required this.size,
    required this.addedAt,
    required this.kind,
  });

  final String id;
  final String name;
  final int size;
  final DateTime addedAt;
  final VaultKind kind;

  String get extension => path.extension(name).toLowerCase().substring(1);

  Map<String, Object> toJson() => {
    'name': name,
    'size': size,
    'addedAt': addedAt.millisecondsSinceEpoch,
    'kind': kind.name,
  };

  factory VaultItem.fromJson(String id, Map<String, dynamic> json) => VaultItem(
    id: id,
    name: json['name'] as String,
    size: json['size'] as int,
    addedAt: DateTime.fromMillisecondsSinceEpoch(
      json['addedAt'] as int,
      isUtc: true,
    ),
    kind: VaultKind.values.byName(json['kind'] as String),
  );
}
