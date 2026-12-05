import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../store/vault_item.dart';

IconData _vaultKindIcon(VaultKind kind) => switch (kind) {
  VaultKind.photo => Icons.image_outlined,
  VaultKind.video => Icons.play_circle_outline,
  VaultKind.document => Icons.description_outlined,
};

Widget vaultPanel(Widget child, {bool interactive = false}) {
  final panel = Material(
    color: const Color(0xFF1C2420),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFF27332C)),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
  return interactive ? SealedPress(scale: 0.985, child: panel) : panel;
}

Widget vaultAction(IconData icon, String label, VoidCallback? tap) =>
    IconButton(
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF1C2420),
        side: const BorderSide(color: Color(0xFF27332C)),
      ),
      tooltip: label,
      onPressed: tap,
      icon: Icon(icon, size: 20),
    );

Widget vaultFileIcon(VaultKind kind) => Container(
  padding: const EdgeInsets.all(8),
  decoration: BoxDecoration(
    color: const Color(0xFF0E3B29),
    borderRadius: BorderRadius.circular(10),
  ),
  child: Icon(_vaultKindIcon(kind), size: 18, color: const Color(0xFF54DEA2)),
);
