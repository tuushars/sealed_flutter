import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../services/vault_repository.dart';
import '../store/vault_sessions.dart';
import '../widgets/vault_chrome.dart';

class VaultsScreen extends StatefulWidget {
  const VaultsScreen({
    super.key,
    required this.sessions,
    required this.onSelect,
    required this.canAccess,
  });

  final VaultSessions sessions;
  final ValueChanged<VaultProfile> onSelect;
  final bool Function() canAccess;

  @override
  State<VaultsScreen> createState() => _VaultsScreenState();
}

class _VaultsScreenState extends State<VaultsScreen> {
  late Future<List<VaultProfile>> _profiles = widget.sessions.list();
  bool _creating = false;

  Future<void> _create() async {
    setState(() => _creating = true);
    final created = await showDialog<VaultProfile>(
      context: context,
      animationStyle: SealedMotion.overlay(context),
      builder: (_) => _CreateVaultDialog(
        create: (name) {
          if (!widget.canAccess()) {
            throw const VaultException('Unlock Sealed to create a vault.');
          }
          return widget.sessions.create(name);
        },
      ),
    );
    if (!mounted) return;
    setState(() => _creating = false);
    if (created != null && widget.canAccess()) widget.onSelect(created);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _profiles,
    builder: (context, snapshot) => SealedLoadingOverlay(
      busy: snapshot.connectionState != ConnectionState.done,
      semanticsLabel: 'Loading vaults',
      child: Scaffold(
        appBar: AppBar(title: const Text('Vaults')),
        body: SafeArea(
          child: Builder(
            builder: (context) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _profiles = widget.sessions.list()),
                    child: const Text('Couldn’t load vaults. Try again'),
                  ),
                );
              }
              final profiles = snapshot.data;
              if (profiles == null) {
                return const SizedBox.expand();
              }
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  for (final profile in profiles)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: vaultPanel(
                        ListTile(
                          leading: const Icon(
                            Icons.folder_outlined,
                            color: Color(0xFF35C58B),
                          ),
                          title: Text(profile.name),
                          subtitle: const Text('Protected on device'),
                          trailing: Icon(
                            profile.id == widget.sessions.state.id
                                ? Icons.check_circle_outline
                                : Icons.chevron_right,
                          ),
                          onTap: _creating
                              ? null
                              : () => widget.onSelect(profile),
                        ),
                        interactive: !_creating,
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: _creating ? null : _create,
                    icon: const Icon(Icons.add),
                    label: const Text('Create New Vault'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _CreateVaultDialog extends StatefulWidget {
  const _CreateVaultDialog({required this.create});

  final Future<VaultProfile> Function(String) create;

  @override
  State<_CreateVaultDialog> createState() => _CreateVaultDialogState();
}

class _CreateVaultDialogState extends State<_CreateVaultDialog> {
  String _name = '';
  String? _error;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final profile = await widget.create(_name);
      if (mounted) Navigator.pop(context, profile);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is VaultException
            ? error.message
            : 'Couldn’t create this vault.';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Create New Vault'),
    content: TextField(
      autofocus: true,
      enabled: !_saving,
      maxLength: 36,
      decoration: InputDecoration(labelText: 'Vault name', errorText: _error),
      onChanged: (value) => setState(() {
        _name = value;
        _error = null;
      }),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _saving || _name.trim().isEmpty ? null : _save,
        child: const Text('Create Vault'),
      ),
    ],
  );
}
