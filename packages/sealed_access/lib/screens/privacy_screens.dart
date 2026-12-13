import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../store/access_bloc.dart';
import '../widgets/retry_countdown.dart';
import '../services/access_repository.dart';

class PrivacySettingsScreen extends StatelessWidget {
  const PrivacySettingsScreen({
    super.key,
    required this.onBack,
    this.onAppIcon,
    this.onAttemptPhoto,
  });

  final VoidCallback onBack;
  final VoidCallback? onAppIcon;
  final ValueChanged<int>? onAttemptPhoto;

  @override
  Widget build(BuildContext context) => _PrivacyForm(
    recovery: false,
    onBack: onBack,
    onAppIcon: onAppIcon,
    onAttemptPhoto: onAttemptPhoto,
  );
}

class ResetPinScreen extends StatelessWidget {
  const ResetPinScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) =>
      _PrivacyForm(recovery: true, onBack: onBack);
}

class _PrivacyForm extends StatefulWidget {
  const _PrivacyForm({
    required this.recovery,
    required this.onBack,
    this.onAppIcon,
    this.onAttemptPhoto,
  });

  final bool recovery;
  final VoidCallback onBack;
  final VoidCallback? onAppIcon;
  final ValueChanged<int>? onAttemptPhoto;

  @override
  State<_PrivacyForm> createState() => _PrivacyFormState();
}

class _PrivacyFormState extends State<_PrivacyForm> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  bool _makingRecoveryCode = false;
  String? _code;
  String? _message;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    final bloc = context.read<AccessBloc>();
    if (bloc.state.busy ||
        (widget.recovery &&
            bloc.state.recoveryRetryAt > bloc.nowMilliseconds) ||
        !_form.currentState!.validate()) {
      return;
    }
    final current = _current.text;
    final next = _next.text;
    FocusScope.of(context).unfocus();
    _current.clear();
    _next.clear();
    _confirmation.clear();
    setState(() {
      _code = null;
      _message = null;
    });
    bloc.add(switch ((widget.recovery, _makingRecoveryCode)) {
      (true, _) => AccessEvent(AccessAction.recover, next, current),
      (false, true) => AccessEvent(AccessAction.createRecovery, current),
      (false, false) => AccessEvent(AccessAction.setDecoy, current, next),
    });
  }

  Future<void> _confirmErase() async {
    final bloc = context.read<AccessBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: SealedMotion.overlay(context),
      builder: (_) => const _EraseVaultDialog(),
    );
    if (confirmed == true &&
        mounted &&
        bloc.state.stage == AccessStage.locked &&
        !bloc.state.busy) {
      bloc.add(const AccessEvent(AccessAction.erase));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccessBloc>().state;
    if (widget.recovery
        ? state.stage != AccessStage.locked
        : state.stage != AccessStage.open || state.decoy) {
      return const Scaffold();
    }
    return RetryCountdown(
      deadline: widget.recovery ? state.recoveryRetryAt : 0,
      nowMilliseconds: () => context.read<AccessBloc>().nowMilliseconds,
      builder: (seconds) => _build(context, state, seconds),
    );
  }

  Widget _build(BuildContext context, AccessState state, int seconds) {
    final showRecoveryForm = !widget.recovery || state.hasRecovery;
    final title = widget.recovery ? 'Recover Vault Access' : 'Settings';
    final message = seconds > 0
        ? 'Too many attempts. Try again in ${seconds}s.'
        : _message;
    return BlocListener<AccessBloc, AccessState>(
      listenWhen: (_, state) =>
          !state.busy &&
          {
            AccessAction.setDecoy,
            AccessAction.createRecovery,
            AccessAction.recover,
            AccessAction.setPhotoCapture,
            AccessAction.clearIntruderLog,
          }.contains(state.result),
      listener: (context, state) {
        if (state.result == AccessAction.recover && state.error == null) {
          widget.onBack();
          return;
        }
        setState(() {
          _code = state.recoveryCode;
          _message =
              state.result == AccessAction.recover &&
                  state.recoveryRetryAt >
                      context.read<AccessBloc>().nowMilliseconds
              ? null
              : state.error ?? state.notice;
        });
      },
      child: SealedLoadingOverlay(
        busy: state.busy,
        semanticsLabel: state.result == AccessAction.erase
            ? 'Erasing vault data'
            : 'Working',
        child: Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            leading: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF1C2420),
                  side: const BorderSide(color: Color(0xFF27332C)),
                ),
                tooltip: 'Go back',
                onPressed: widget.onBack,
                icon: const Icon(Icons.chevron_left),
              ),
            ),
          ),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.onAppIcon case final onAppIcon?)
                          SealedPress(
                            enabled: !state.busy,
                            scale: 0.985,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.apps_outlined,
                                color: Color(0xFF35C58B),
                              ),
                              title: const Text('App Icon'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: state.busy ? null : onAppIcon,
                            ),
                          ),
                        if (!widget.recovery) ...[
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(
                              Icons.fingerprint,
                              color: Color(0xFF35C58B),
                            ),
                            title: const Text('Biometric unlock'),
                            subtitle: const Text(
                              'Use your device’s Face ID or fingerprint to unlock Sealed.',
                            ),
                            value: state.biometric,
                            onChanged: state.busy
                                ? null
                                : (enabled) => context.read<AccessBloc>().add(
                                    AccessEvent(
                                      enabled
                                          ? AccessAction.enableBiometrics
                                          : AccessAction.disableBiometrics,
                                    ),
                                  ),
                          ),
                          if ((state.result == AccessAction.enableBiometrics ||
                                  state.result ==
                                      AccessAction.disableBiometrics) &&
                              state.error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  state.error!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            ),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.shield_outlined,
                              color: Color(0xFF35C58B),
                            ),
                            title: const Text('Intruder Detection'),
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Log failed PIN attempts'),
                                subtitle: const Text(
                                  'Timestamps are kept on this device.',
                                ),
                                value: state.logFailedPins,
                                onChanged: state.busy
                                    ? null
                                    : (enabled) =>
                                          context.read<AccessBloc>().add(
                                            AccessEvent(
                                              AccessAction.setIntruderLogging,
                                              enabled ? 'enabled' : 'disabled',
                                            ),
                                          ),
                              ),
                              if (widget.onAttemptPhoto != null)
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'Take a photo after 5 failed PINs',
                                  ),
                                  subtitle: const Text(
                                    'Uses the front camera while Sealed is open. A camera notice appears when a photo is taken.',
                                  ),
                                  value: state.captureFailedPins,
                                  onChanged: state.busy || !state.logFailedPins
                                      ? null
                                      : (enabled) =>
                                            context.read<AccessBloc>().add(
                                              AccessEvent(
                                                AccessAction.setPhotoCapture,
                                                enabled
                                                    ? 'enabled'
                                                    : 'disabled',
                                              ),
                                            ),
                                ),
                              if (state.failedPinTimes.isEmpty)
                                const ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('No failed attempts'),
                                )
                              else ...[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Flexible(
                                      child: Text('Recent Failed Attempts'),
                                    ),
                                    TextButton(
                                      onPressed: state.busy
                                          ? null
                                          : () =>
                                                context.read<AccessBloc>().add(
                                                  const AccessEvent(
                                                    AccessAction
                                                        .clearIntruderLog,
                                                  ),
                                                ),
                                      child: const Text('Clear'),
                                    ),
                                  ],
                                ),
                                for (final time in state.failedPinTimes)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.lock_outline),
                                    trailing: widget.onAttemptPhoto == null
                                        ? null
                                        : const Icon(Icons.chevron_right),
                                    onTap: widget.onAttemptPhoto == null
                                        ? null
                                        : () => widget.onAttemptPhoto!(time),
                                    title: Text(
                                      DateTime.fromMillisecondsSinceEpoch(time)
                                          .toLocal()
                                          .toString()
                                          .split('.')
                                          .first,
                                    ),
                                  ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Advanced Privacy',
                            style: TextStyle(
                              color: Color(0xFF9CA8A0),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: false,
                                label: Text('Decoy Vault'),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text('Recovery'),
                              ),
                            ],
                            selected: {_makingRecoveryCode},
                            onSelectionChanged: state.busy
                                ? null
                                : (selection) {
                                    _form.currentState?.reset();
                                    _current.clear();
                                    _next.clear();
                                    _confirmation.clear();
                                    setState(() {
                                      _makingRecoveryCode = selection.single;
                                      _code = null;
                                      _message = null;
                                    });
                                  },
                          ),
                          const SizedBox(height: 24),
                        ],
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1C2420),
                            border: Border.all(color: const Color(0xFF27332C)),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  widget.recovery || _makingRecoveryCode
                                      ? Icons.key_outlined
                                      : Icons.layers_outlined,
                                  color: const Color(0xFF35C58B),
                                  size: 28,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  widget.recovery
                                      ? state.hasRecovery
                                            ? 'Use your local recovery key'
                                            : 'No recovery code set up'
                                      : _makingRecoveryCode
                                      ? 'Local recovery key'
                                      : 'Decoy Vault',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.recovery
                                      ? state.hasRecovery
                                            ? 'Enter your saved recovery code and choose a new PIN. Your files will stay in Sealed.'
                                            : state.biometric
                                            ? 'Return to unlock with biometrics if you can. To set a new PIN without a recovery code, erase Sealed and start over.'
                                            : 'To set a new PIN without a recovery code, erase Sealed and start over.'
                                      : _makingRecoveryCode
                                      ? 'Keep this one-time code somewhere private. Creating a new code replaces your previous code.'
                                      : 'An alternate PIN opens a separate vault. You can add files to that vault after unlocking with its PIN.',
                                  style: const TextStyle(
                                    color: Color(0xFF9CA8A0),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (showRecoveryForm) ...[
                          if (widget.recovery)
                            TextFormField(
                              controller: _current,
                              enabled: !state.busy,
                              obscureText: true,
                              autocorrect: false,
                              enableSuggestions: false,
                              decoration: const InputDecoration(
                                labelText: 'Recovery key',
                              ),
                              validator: (value) =>
                                  value == null ||
                                      !RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(
                                        value.replaceAll(RegExp(r'[\s-]'), ''),
                                      )
                                  ? 'Enter your 32-character recovery code.'
                                  : null,
                            )
                          else
                            _pin(_current, 'Main PIN', state.busy),
                          if (!_makingRecoveryCode) ...[
                            const SizedBox(height: 12),
                            _pin(
                              _next,
                              widget.recovery ? 'New PIN' : 'Alternate PIN',
                              state.busy,
                            ),
                            const SizedBox(height: 12),
                            _pin(
                              _confirmation,
                              'Confirm PIN',
                              state.busy,
                              confirmation: true,
                            ),
                          ],
                          const SizedBox(height: 16),
                        ],
                        if (message != null) ...[
                          Semantics(liveRegion: true, child: Text(message)),
                          const SizedBox(height: 12),
                        ],
                        if (_makingRecoveryCode && _code == null) ...[
                          Text(
                            state.hasRecovery
                                ? 'Recovery code set up'
                                : 'No recovery code set up',
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_code case final code?) ...[
                          const Text('Save your recovery code now.'),
                          const SizedBox(height: 8),
                          Text(
                            code,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (showRecoveryForm)
                          FilledButton(
                            onPressed: state.busy || seconds > 0
                                ? null
                                : _submit,
                            child: Text(
                              widget.recovery
                                  ? 'Verify & Reset PIN'
                                  : _makingRecoveryCode
                                  ? 'Create recovery code'
                                  : 'Save alternate PIN',
                            ),
                          ),
                        if (widget.recovery) ...[
                          if (state.hasRecovery) const SizedBox(height: 16),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .error,
                            ),
                            onPressed: state.busy ? null : _confirmErase,
                            child: Text(
                              state.hasRecovery
                                  ? 'I lost my recovery code'
                                  : 'Erase vault and start over',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pin(
    TextEditingController controller,
    String label,
    bool busy, {
    bool confirmation = false,
  }) => TextFormField(
    controller: controller,
    enabled: !busy,
    obscureText: true,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      if (!AccessRepository.validPin(value ?? '')) return 'Enter six digits.';
      if (confirmation && value != _next.text) return 'PINs must match.';
      return null;
    },
  );
}

class _EraseVaultDialog extends StatefulWidget {
  const _EraseVaultDialog();

  @override
  State<_EraseVaultDialog> createState() => _EraseVaultDialogState();
}

class _EraseVaultDialogState extends State<_EraseVaultDialog> {
  bool _confirmed = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Permanently erase Sealed?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This deletes all files and settings stored in Sealed on this device. Erased vault files cannot be recovered. Originals outside Sealed stay in place.',
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Type ERASE to confirm',
            ),
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            onChanged: (value) =>
                setState(() => _confirmed = value.trim() == 'ERASE'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          backgroundColor: Theme.of(context).colorScheme.error,
          foregroundColor: Theme.of(context).colorScheme.onError,
        ),
        onPressed: _confirmed ? () => Navigator.pop(context, true) : null,
        child: const Text('Erase all vault data'),
      ),
    ],
  );
}
