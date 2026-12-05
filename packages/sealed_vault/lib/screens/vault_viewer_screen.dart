import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../store/vault_cubit.dart';
import '../store/vault_item.dart';
import '../widgets/vault_chrome.dart';
import '../widgets/vault_preview.dart';

class VaultViewerScreen extends StatelessWidget {
  const VaultViewerScreen({
    super.key,
    required this.item,
    required this.cubit,
    required this.canAccess,
    required this.onClose,
  });

  final VaultCubit cubit;
  final bool Function() canAccess;
  final VoidCallback onClose;

  final VaultItem item;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<VaultCubit, VaultState>(bloc: cubit, builder: _buildViewer);

  Widget _buildViewer(BuildContext context, VaultState state) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12, right: 4),
          child: vaultAction(Icons.chevron_left, 'Go back', onClose),
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: vaultAction(
              Icons.delete_outline,
              'Delete file',
              state.busy ? null : () => _confirmDelete(context),
            ),
          ),
        ],
      ),
      body: VaultPreview(item: item, repository: cubit.repository),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: SealedMotion.overlay(context),
      builder: (dialog) => AlertDialog(
        title: const Text('Delete from Sealed?'),
        content: const Text(
          'This permanently removes the copy inside Sealed. Your original file stays where it was.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted || !canAccess()) {
      return;
    }
    final deleted = await cubit.delete(item);
    if (!context.mounted || !canAccess()) return;
    if (deleted) {
      onClose();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sealed couldn’t delete the file.')),
      );
    }
  }
}
