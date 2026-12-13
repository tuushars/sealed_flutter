import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../services/vault_picker.dart';
import '../store/vault_cubit.dart';
import '../store/vault_item.dart';
import '../widgets/vault_chrome.dart';
import '../widgets/photo_tile.dart';
import '../utils/file_size.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({
    super.key,
    required this.cubit,
    required this.canAccess,
    required this.onLock,
    required this.onOpen,
    this.onSettings,
    this.onVaults,
    this.onPasswords,
    this.onNotes,
    this.name = 'Personal Vault',
  });

  final VaultCubit cubit;
  final bool Function() canAccess;
  final VoidCallback onLock;
  final ValueChanged<VaultItem> onOpen;
  final VoidCallback? onSettings;
  final VoidCallback? onVaults;
  final VoidCallback? onPasswords;
  final VoidCallback? onNotes;
  final String name;

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  VaultKind? _filter;
  bool _home = true;

  void _showFiles([VaultKind? filter]) => setState(() {
    _home = false;
    _filter = filter;
  });

  @override
  Widget build(BuildContext context) => BlocBuilder<VaultCubit, VaultState>(
    bloc: widget.cubit,
    builder: _buildGallery,
  );

  Widget _buildGallery(BuildContext context, VaultState state) {
    final visible = _home
        ? state.items.take(5).toList()
        : state.items
              .where((item) => _filter == null || _filter == item.kind)
              .toList();
    final theme = Theme.of(context);
    return SealedLoadingOverlay(
      busy: state.busy,
      semanticsLabel: 'Working on vault files',
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 20,
          toolbarHeight: _home ? 72 : 64,
          title: _home
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'Local · Protected on Device',
                      style: TextStyle(color: Color(0xFF9CA8A0), fontSize: 12),
                    ),
                  ],
                )
              : Text(
                  _filter?.label ?? 'Files',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
          actions: [
            if (widget.onSettings != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: vaultAction(
                  Icons.settings_outlined,
                  'Privacy settings',
                  widget.onSettings!,
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: vaultAction(
                Icons.lock_outline,
                'Lock vault',
                widget.onLock,
              ),
            ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF101412),
            border: Border(top: BorderSide(color: Color(0xFF27332C))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _nav(
                    Icons.home_outlined,
                    'Home',
                    _home,
                    () => setState(() => _home = true),
                  ),
                  _nav(Icons.folder_outlined, 'Files', !_home, _showFiles),
                  Semantics(
                    label: 'Import files',
                    button: true,
                    child: SealedPress(
                      enabled: !state.busy && !state.failed,
                      scale: 0.92,
                      child: FloatingActionButton.small(
                        heroTag: null,
                        tooltip: 'Import files',
                        shape: const CircleBorder(),
                        elevation: 0,
                        onPressed: state.busy || state.failed
                            ? null
                            : _showImport,
                        child: const Icon(Icons.add),
                      ),
                    ),
                  ),
                  if (widget.onVaults case final openVaults?)
                    _nav(Icons.layers_outlined, 'Vaults', false, openVaults)
                  else
                    _nav(Icons.lock_outline, 'Lock', false, widget.onLock),
                  if (widget.onSettings != null)
                    _nav(
                      Icons.settings_outlined,
                      'Settings',
                      false,
                      widget.onSettings!,
                    ),
                ],
              ),
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: SealedReveal(
            key: ValueKey((_home, _filter)),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  sliver: SliverList.list(
                    children: [
                      if (state.notice case final notice?)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(notice),
                          ),
                        ),
                      if (state.failed)
                        TextButton(
                          onPressed: widget.cubit.load,
                          child: const Text('Refresh vault'),
                        ),
                      if (_home) ...[
                        _storageCard(state.items),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Categories',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextButton(
                              onPressed: _showFiles,
                              child: const Text('View all'),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            for (final kind in VaultKind.values) ...[
                              if (kind != VaultKind.photo)
                                const SizedBox(width: 8),
                              Expanded(
                                child: _category(
                                  kind,
                                  state.items
                                      .where((item) => item.kind == kind)
                                      .length,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (widget.onPasswords != null ||
                            widget.onNotes != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                if (widget.onPasswords
                                    case final openPasswords?)
                                  Expanded(
                                    child: _recordLink(
                                      Icons.key_outlined,
                                      'Passwords',
                                      openPasswords,
                                    ),
                                  ),
                                if (widget.onPasswords != null &&
                                    widget.onNotes != null)
                                  const SizedBox(width: 8),
                                if (widget.onNotes case final openNotes?)
                                  Expanded(
                                    child: _recordLink(
                                      Icons.sticky_note_2_outlined,
                                      'Notes',
                                      openNotes,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 28),
                        const Text(
                          'Recently imported',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ] else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _chip('All files', null),
                              for (final kind in VaultKind.values)
                                _chip(kind.label, kind),
                            ],
                          ),
                        ),
                      if (visible.isEmpty && !state.busy)
                        vaultPanel(
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 26,
                              horizontal: 14,
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.folder_open_outlined,
                                  size: 34,
                                  color: Color(0xFF35C58B),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _filter == null || _home
                                      ? 'Your vault is empty'
                                      : 'No ${_filter!.label.toLowerCase()}',
                                  style: theme.textTheme.titleMedium,
                                ),
                                if (_home || _filter == null)
                                  const Text(
                                    'Import photos, videos, PDFs or text files.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFF9CA8A0),
                                      fontSize: 13,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (visible.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: !_home && _filter == VaultKind.photo
                        ? SliverGrid.builder(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                ),
                            itemCount: visible.length,
                            itemBuilder: (_, index) {
                              final item = visible[index];
                              return PhotoTile(
                                key: ValueKey(item.id),
                                item: item,
                                repository: widget.cubit.repository,
                                open: () => widget.onOpen(item),
                              );
                            },
                          )
                        : SliverList.builder(
                            itemCount: visible.length,
                            itemBuilder: (_, index) {
                              final item = visible[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: vaultPanel(
                                  ListTile(
                                    leading: vaultFileIcon(item.kind),
                                    title: Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      formatVaultFileSize(item.size),
                                      style: const TextStyle(
                                        color: Color(0xFF9CA8A0),
                                        fontSize: 12,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right,
                                      size: 18,
                                    ),
                                    onTap: () => widget.onOpen(item),
                                  ),
                                  interactive: true,
                                ),
                              );
                            },
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showImport() async {
    final selected = await showModalBottomSheet<VaultImportSource>(
      context: context,
      sheetAnimationStyle: SealedMotion.overlay(context),
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C2420),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Import to ${widget.name}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  vaultAction(
                    Icons.close,
                    'Close import sheet',
                    () => Navigator.pop(sheet),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Files are copied into encrypted local storage.',
                style: TextStyle(color: Color(0xFF9CA8A0)),
              ),
              const SizedBox(height: 16),
              _importChoice(
                sheet,
                VaultImportSource.gallery,
                Icons.photo_library_outlined,
                'Gallery',
                'Choose photos and videos',
              ),
              const SizedBox(height: 8),
              _importChoice(
                sheet,
                VaultImportSource.camera,
                Icons.photo_camera_outlined,
                'Camera',
                'Take a photo',
              ),
              const SizedBox(height: 8),
              _importChoice(
                sheet,
                VaultImportSource.files,
                Icons.folder_open_outlined,
                'Browse files',
                'Photos, videos, documents',
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && mounted && widget.canAccess()) {
      await widget.cubit.importFrom(selected);
    }
  }

  Widget _importChoice(
    BuildContext sheet,
    VaultImportSource source,
    IconData icon,
    String title,
    String subtitle,
  ) => vaultPanel(
    ListTile(
      leading: Icon(icon, color: const Color(0xFF35C58B)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.pop(sheet, source),
    ),
    interactive: true,
  );

  Widget _storageCard(List<VaultItem> items) => vaultPanel(
    Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                color: Color(0xFF35C58B),
                size: 19,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Protected on Device',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '${items.length} files',
                style: const TextStyle(color: Color(0xFF9CA8A0), fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFF3D4A42)),
          const SizedBox(height: 12),
          Text(
            '${formatVaultFileSize(items.fold(0, (size, item) => size + item.size))} used locally',
            style: const TextStyle(color: Color(0xFF9CA8A0), fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _recordLink(IconData icon, String title, VoidCallback open) =>
      vaultPanel(
        TextButton.icon(
          onPressed: open,
          icon: Icon(icon, size: 18),
          label: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        ),
      );

  Widget _category(VaultKind kind, int count) => vaultPanel(
    InkWell(
      onTap: () => _showFiles(kind),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            vaultFileIcon(kind),
            const SizedBox(height: 8),
            Text(
              kind.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '$count',
              style: const TextStyle(color: Color(0xFF9CA8A0), fontSize: 12),
            ),
          ],
        ),
      ),
    ),
    interactive: true,
  );

  Widget _chip(String label, VaultKind? kind) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: SealedPress(
      scale: 0.94,
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == kind,
        showCheckmark: false,
        shape: const StadiumBorder(),
        selectedColor: const Color(0xFF35C58B),
        labelStyle: TextStyle(
          color: _filter == kind ? const Color(0xFF062417) : null,
        ),
        onSelected: (_) => _showFiles(kind),
      ),
    ),
  );

  Widget _nav(IconData icon, String label, bool selected, VoidCallback tap) {
    final color = selected ? const Color(0xFF35C58B) : const Color(0xFF9CA8A0);
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: SealedPress(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: tap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 5,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: color),
                        duration: SealedMotion.duration(
                          context,
                          SealedMotion.change,
                        ),
                        builder: (_, tint, _) =>
                            Icon(icon, color: tint, size: 22),
                      ),
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: SealedMotion.duration(
                          context,
                          SealedMotion.change,
                        ),
                        style: TextStyle(color: color, fontSize: 10),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
