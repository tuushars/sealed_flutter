import 'package:material_ui/material_ui.dart';
import 'package:sealed_vault/sealed_vault.dart';

class PasswordsScreen extends StatelessWidget {
  const PasswordsScreen({super.key, required this.store, required this.onEdit});

  final VaultRecordStore store;
  final Future<bool?> Function(String?) onEdit;

  @override
  Widget build(BuildContext context) => VaultRecordListScreen(
    store: store,
    kind: VaultRecordKind.password,
    title: 'Passwords',
    singular: 'password',
    icon: Icons.key_outlined,
    onEdit: onEdit,
  );
}

class PasswordEditorScreen extends StatelessWidget {
  const PasswordEditorScreen({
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
    kind: VaultRecordKind.password,
    singular: 'password',
    id: id,
    canAccess: canAccess,
    onSaved: onSaved,
    subtitleKey: 'username',
    fields: const [
      VaultRecordField('title', 'Title', required: true, maxLength: 120),
      VaultRecordField('username', 'Username'),
      VaultRecordField(
        'password',
        'Password',
        required: true,
        secret: true,
        maxLength: 1024,
      ),
      VaultRecordField(
        'website',
        'Website',
        keyboardType: TextInputType.url,
        maxLength: 1024,
      ),
    ],
  );
}
