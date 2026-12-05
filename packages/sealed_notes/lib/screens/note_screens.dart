import 'package:material_ui/material_ui.dart';
import 'package:sealed_vault/sealed_vault.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key, required this.store, required this.onEdit});

  final VaultRecordStore store;
  final Future<bool?> Function(String?) onEdit;

  @override
  Widget build(BuildContext context) => VaultRecordListScreen(
    store: store,
    kind: VaultRecordKind.note,
    title: 'Notes',
    singular: 'note',
    icon: Icons.sticky_note_2_outlined,
    onEdit: onEdit,
  );
}

class NoteEditorScreen extends StatelessWidget {
  const NoteEditorScreen({
    super.key,
    required this.store,
    required this.canAccess,
    required this.onSaved,
    this.id,
  });

  final VaultRecordStore store;
  final bool Function() canAccess;
  final VoidCallback onSaved;
  final String? id;

  @override
  Widget build(BuildContext context) => VaultRecordEditorScreen(
    store: store,
    kind: VaultRecordKind.note,
    singular: 'note',
    id: id,
    canAccess: canAccess,
    onSaved: onSaved,
    fields: const [
      VaultRecordField('title', 'Title', required: true, maxLength: 120),
      VaultRecordField(
        'body',
        'Note',
        maxLength: 16000,
        lines: 8,
        keyboardType: TextInputType.multiline,
      ),
    ],
  );
}
