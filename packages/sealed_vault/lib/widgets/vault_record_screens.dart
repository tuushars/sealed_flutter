import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../services/vault_record_store.dart';
import '../services/vault_repository.dart';
import '../store/vault_records_cubit.dart';
import 'vault_chrome.dart';

class VaultRecordListScreen extends StatelessWidget {
  const VaultRecordListScreen({
    super.key,
    required this.store,
    required this.kind,
    required this.title,
    required this.singular,
    required this.icon,
    required this.onEdit,
    this.entriesSliver,
    this.bodyDecoration,
  });

  final VaultRecordStore store;
  final VaultRecordKind kind;
  final String title;
  final String singular;
  final IconData icon;
  final Future<bool?> Function(String? id) onEdit;
  final Widget Function(List<VaultRecordSummary>, ValueChanged<String>)?
  entriesSliver;
  final Decoration? bodyDecoration;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => VaultRecordsCubit(store, kind)..load(),
    child: BlocBuilder<VaultRecordsCubit, VaultRecordsState>(
      builder: (context, state) {
        final cubit = context.read<VaultRecordsCubit>();
        Future<void> edit(String? id) async {
          if (await onEdit(id) == true) await cubit.load();
        }

        return SealedLoadingOverlay(
          busy: state.loading,
          semanticsLabel: 'Loading $title',
          child: Scaffold(
            appBar: AppBar(title: Text(title)),
            floatingActionButton: SealedPress(
              child: FloatingActionButton.extended(
                heroTag: null,
                onPressed: () => edit(null),
                icon: const Icon(Icons.add),
                label: Text('New $singular'),
              ),
            ),
            body: Container(
              decoration: bodyDecoration,
              child: SafeArea(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      sliver: SliverList.list(
                        children: [
                          if (state.failed)
                            ListTile(
                              title: const Text(
                                'Sealed couldn’t load these entries.',
                              ),
                              trailing: TextButton(
                                onPressed: cubit.load,
                                child: const Text('Try again'),
                              ),
                            ),
                          if (!state.loading &&
                              !state.failed &&
                              state.entries.isEmpty)
                            vaultPanel(
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  children: [
                                    Icon(
                                      icon,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      size: 36,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No ${title.toLowerCase()} yet',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Add a $singular to keep it in this vault.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (state.entries.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver:
                            entriesSliver?.call(state.entries, edit) ??
                            SliverList.builder(
                              itemCount: state.entries.length,
                              itemBuilder: (context, index) {
                                final entry = state.entries[index];
                                return Padding(
                                  key: ValueKey(entry.id),
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: vaultPanel(
                                    ListTile(
                                      leading: Icon(
                                        icon,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                      title: Text(
                                        entry.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: entry.subtitle.isEmpty
                                          ? null
                                          : Text(
                                              entry.subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () => edit(entry.id),
                                    ),
                                    interactive: true,
                                  ),
                                );
                              },
                            ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class VaultRecordField {
  const VaultRecordField(
    this.key,
    this.label, {
    this.required = false,
    this.secret = false,
    this.maxLength = 256,
    this.lines = 1,
    this.keyboardType,
    this.style,
    this.inputDecoration,
  });

  final String key;
  final String label;
  final bool required;
  final bool secret;
  final int maxLength;
  final int lines;
  final TextInputType? keyboardType;
  final TextStyle? style;
  final InputDecoration? inputDecoration;
}

class VaultRecordEditorScreen extends StatefulWidget {
  const VaultRecordEditorScreen({
    super.key,
    required this.store,
    required this.kind,
    required this.singular,
    required this.fields,
    required this.canAccess,
    required this.onSaved,
    this.subtitleKey,
    this.subtitleBuilder,
    this.bodyDecoration,
    this.id,
  });

  final VaultRecordStore store;
  final VaultRecordKind kind;
  final String singular;
  final List<VaultRecordField> fields;
  final bool Function() canAccess;
  final VoidCallback onSaved;
  final String? subtitleKey;
  final String Function(Map<String, String>)? subtitleBuilder;
  final Decoration? bodyDecoration;
  final String? id;

  @override
  State<VaultRecordEditorScreen> createState() =>
      _VaultRecordEditorScreenState();
}

class _VaultRecordEditorScreenState extends State<VaultRecordEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final field in widget.fields) field.key: TextEditingController(),
  };
  late final AppLifecycleListener _lifecycle;
  bool _revealSecret = false;
  bool _busy = false;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        if (_revealSecret) setState(() => _revealSecret = false);
      },
    );
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.id == null) {
      _loaded = true;
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final values = await widget.store.readRecord(widget.kind, widget.id!);
      if (!mounted || !widget.canAccess()) return;
      for (final entry in _controllers.entries) {
        entry.value.text = values[entry.key] ?? '';
      }
      setState(() => _loaded = true);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error, 'open'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error, String action) => error is VaultException
      ? error.message
      : 'Sealed couldn’t $action this ${widget.singular}.';

  Future<void> _save() async {
    if (_busy || !widget.canAccess() || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final fields = {
      for (final entry in _controllers.entries) entry.key: entry.value.text,
    };
    fields['title'] = fields['title']!.trim();
    await _write(
      'save',
      () => widget.store.saveRecord(
        widget.kind,
        id: widget.id,
        title: fields['title']!,
        subtitle:
            widget.subtitleBuilder?.call(fields) ??
            fields[widget.subtitleKey] ??
            '',
        fields: fields,
      ),
    );
  }

  Future<void> _delete() async {
    if (_busy || !widget.canAccess()) return;
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: SealedMotion.overlay(context),
      builder: (dialog) => AlertDialog(
        title: Text('Delete this ${widget.singular}?'),
        content: const Text(
          'This permanently removes the entry from this vault.',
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
    if (confirmed == true && mounted && widget.canAccess()) {
      await _write(
        'delete',
        () => widget.store.deleteRecord(widget.kind, widget.id!),
      );
    }
  }

  Future<void> _write(String action, Future<void> Function() operation) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
      if (mounted && widget.canAccess()) widget.onSaved();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error, action));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SealedLoadingOverlay(
    busy: _busy,
    semanticsLabel: 'Working',
    child: Scaffold(
      appBar: AppBar(
        title: Text('${widget.id == null ? 'New' : 'Edit'} ${widget.singular}'),
        actions: [
          if (widget.id != null && _loaded)
            IconButton(
              tooltip: 'Delete ${widget.singular}',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Container(
        decoration: widget.bodyDecoration,
        child: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Semantics(liveRegion: true, child: Text(error)),
                  ),
                if (!_loaded && !_busy)
                  TextButton(onPressed: _load, child: const Text('Try again')),
                if (_loaded) ...[
                  for (final field in widget.fields)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextFormField(
                        controller: _controllers[field.key],
                        enabled: !_busy,
                        obscureText: field.secret && !_revealSecret,
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        smartDashesType: field.secret
                            ? SmartDashesType.disabled
                            : null,
                        smartQuotesType: field.secret
                            ? SmartQuotesType.disabled
                            : null,
                        maxLength: field.maxLength,
                        minLines: field.lines,
                        maxLines: field.lines == 1 ? 1 : null,
                        keyboardType: field.keyboardType,
                        style: field.style,
                        decoration:
                            field.inputDecoration ??
                            InputDecoration(
                              labelText: field.label,
                              alignLabelWithHint: field.lines > 1,
                              suffixIcon: field.secret
                                  ? IconButton(
                                      tooltip: _revealSecret
                                          ? 'Hide password'
                                          : 'Show password',
                                      onPressed: _busy
                                          ? null
                                          : () => setState(
                                              () => _revealSecret =
                                                  !_revealSecret,
                                            ),
                                      icon: Icon(
                                        _revealSecret
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    )
                                  : null,
                            ),
                        validator: (value) {
                          final text = value ?? '';
                          if (field.required &&
                              (field.secret ? text : text.trim()).isEmpty) {
                            return 'Enter ${field.label.toLowerCase()}.';
                          }
                          return null;
                        },
                      ),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text('Save ${widget.singular}'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
