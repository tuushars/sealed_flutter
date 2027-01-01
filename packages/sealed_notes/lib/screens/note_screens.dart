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
    bodyDecoration: _notebookBackground,
    entriesSliver: (entries, onOpen) => _NoteGrid(entries, onOpen),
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
    bodyDecoration: _notebookBackground,
    subtitleBuilder: (fields) => String.fromCharCodes(
      (fields['body'] ?? '')
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ')
          .runes
          .take(140),
    ),
    fields: const [
      VaultRecordField(
        'title',
        'Title',
        required: true,
        maxLength: 120,
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
        inputDecoration: InputDecoration(
          labelText: 'Title',
          contentPadding: EdgeInsets.symmetric(vertical: 12),
          filled: false,
          border: InputBorder.none,
        ),
      ),
      VaultRecordField(
        'body',
        'Note',
        maxLength: 16000,
        lines: 8,
        keyboardType: TextInputType.multiline,
        style: TextStyle(fontSize: 16, height: 1.55),
        inputDecoration: InputDecoration(
          labelText: 'Note',
          alignLabelWithHint: true,
          contentPadding: EdgeInsets.symmetric(vertical: 12),
          filled: false,
          border: InputBorder.none,
        ),
      ),
    ],
  );
}

const _notebookBackground = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment.topRight,
    radius: 1.25,
    colors: [Color(0xFF263A32), Color(0xFF101412)],
  ),
);

class _NoteGrid extends StatelessWidget {
  const _NoteGrid(this.entries, this.onOpen);

  final List<VaultRecordSummary> entries;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final columns = constraints.crossAxisExtent >= 300 && scale <= 1.35
          ? 2
          : 1;
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent: 184 * scale.clamp(1.0, double.infinity),
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) => _NoteCard(
          key: ValueKey(entries[index].id),
          entry: entries[index],
          onOpen: onOpen,
        ),
      );
    },
  );
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({super.key, required this.entry, required this.onOpen});

  static const _palettes = [
    (Color(0xFF254538), Color(0xFF192923), Color(0xFF8AE2B3)),
    (Color(0xFF3A344E), Color(0xFF242331), Color(0xFFD5C4FC)),
    (Color(0xFF443C2B), Color(0xFF29271F), Color(0xFFE9D39C)),
  ];

  final VaultRecordSummary entry;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final colorIndex = entry.id.codeUnits.fold(0, (sum, code) => sum + code);
    final (light, dark, accent) = _palettes[colorIndex % _palettes.length];
    const radius = BorderRadius.all(Radius.circular(22));
    return Material(
      color: dark,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: accent.withValues(alpha: .35)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [light, dark],
          ),
        ),
        child: InkWell(
          onTap: () => onOpen(entry.id),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.notes_rounded, color: accent, size: 18),
                const SizedBox(height: 8),
                Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFF4F7F4),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                if (entry.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Expanded(
                    child: Text(
                      entry.subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFD5DFD7),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                Text(
                  MaterialLocalizations.of(context)
                      .formatShortDate(entry.updatedAt.toLocal()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: accent, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
