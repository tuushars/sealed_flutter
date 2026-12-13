import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../store/access_bloc.dart';
import '../utils/access_dispatch.dart';
import '../widgets/access_layout.dart';
import '../utils/access_colors.dart';
import '../widgets/pin_keypad_widgets.dart';
import '../widgets/retry_countdown.dart';

class CreatePinScreen extends StatelessWidget {
  const CreatePinScreen({super.key});

  @override
  Widget build(BuildContext context) => const _PinPage(creating: true);
}

class UnlockScreen extends StatelessWidget {
  const UnlockScreen({super.key, required this.onForgotPin});

  final VoidCallback onForgotPin;

  @override
  Widget build(BuildContext context) =>
      _PinPage(creating: false, onForgotPin: onForgotPin);
}

class _PinPage extends StatefulWidget {
  const _PinPage({required this.creating, this.onForgotPin});

  final bool creating;
  final VoidCallback? onForgotPin;

  @override
  State<_PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<_PinPage> {
  static const _letters = [
    '',
    '',
    'ABC',
    'DEF',
    'GHI',
    'JKL',
    'MNO',
    'PQRS',
    'TUV',
    'WXYZ',
  ];
  String _digits = '';
  String? _original;
  String? _mismatch;

  void _add(String value) {
    final bloc = context.read<AccessBloc>();
    if (_digits.length >= 6 ||
        bloc.state.busy ||
        (!widget.creating && bloc.state.retryAt > bloc.nowMilliseconds)) {
      return;
    }
    setState(() {
      _digits += value;
      _mismatch = null;
    });
    if (_digits.length != 6) return;
    final entered = _digits;
    if (widget.creating && _original == null) {
      setState(() {
        _original = entered;
        _digits = '';
      });
    } else if (widget.creating && _original != entered) {
      setState(() {
        _digits = '';
        _mismatch = 'PINs must match.';
      });
    } else {
      setState(() => _digits = '');
      dispatchAccess(
        context,
        widget.creating ? AccessAction.createPin : AccessAction.unlock,
        entered,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccessBloc>().state;
    return RetryCountdown(
      deadline: widget.creating ? 0 : state.retryAt,
      nowMilliseconds: () => context.read<AccessBloc>().nowMilliseconds,
      builder: (seconds) => _build(context, state, seconds),
    );
  }

  Widget _build(BuildContext context, AccessState state, int seconds) {
    final confirming = _original != null;
    final error = seconds > 0
        ? 'Too many attempts. Try again in ${seconds}s.'
        : _mismatch ??
              (state.result == AccessAction.recover ? null : state.error);
    return SealedLoadingOverlay(
      busy: state.busy,
      semanticsLabel: 'Verifying PIN',
      child: AccessFrame(
        top: widget.creating
            ? Row(
                children: [
                  AccessRoundIcon(
                    icon: Icons.chevron_left,
                    label: 'Go back',
                    onPressed: state.busy
                        ? null
                        : () {
                            if (confirming) {
                              setState(() {
                                _original = null;
                                _digits = '';
                                _mismatch = null;
                              });
                            } else {
                              dispatchAccess(
                                context,
                                AccessAction.backToOnboarding,
                              );
                            }
                          },
                  ),
                  Expanded(
                    child: Text(
                      confirming
                          ? 'Step 2 of 2 · Confirm PIN'
                          : 'Step 1 of 2 · Create PIN',
                      style: const TextStyle(color: accessMuted),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              )
            : const VaultBadge(),
        center: Column(
          children: [
            const AccessEmblem(Icons.lock_outline, compact: true),
            const SizedBox(height: 16),
            AccessCopy(
              widget.creating
                  ? confirming
                        ? 'Confirm your PIN'
                        : 'Create a 6-digit PIN'
                  : 'Enter Vault PIN',
              widget.creating
                  ? confirming
                        ? 'Enter the same PIN again.'
                        : 'You’ll confirm this PIN on the next step.'
                  : state.biometric
                  ? 'Unlock with 6-digit PIN or biometrics'
                  : 'Unlock with your 6-digit PIN',
              size: 22,
            ),
            const SizedBox(height: 24),
            Semantics(
              label: '${_digits.length} of 6 PIN digits entered',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < 6; index++)
                    AnimatedContainer(
                      duration: SealedMotion.duration(
                        context,
                        SealedMotion.pressIn,
                      ),
                      curve: SealedMotion.settling,
                      margin: const EdgeInsets.symmetric(horizontal: 7),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: index < _digits.length
                            ? accessEmerald
                            : accessPanel,
                        border: Border.all(
                          color: index == _digits.length
                              ? accessEmerald
                              : accessBorder,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (error != null || state.notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error ?? state.notice!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: error == null
                          ? accessMuted
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottom: Column(
          children: [
            for (var row = 0; row < 4; row++) ...[
              if (row > 0) const SizedBox(height: 12),
              Row(
                children: [
                  for (var column = 0; column < 3; column++) ...[
                    if (column > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _key(row, column, state.busy || seconds > 0),
                    ),
                  ],
                ],
              ),
            ],
            if (!widget.creating)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (state.biometric)
                    TextButton.icon(
                      onPressed: state.busy
                          ? null
                          : () => dispatchAccess(
                              context,
                              AccessAction.useBiometrics,
                            ),
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Unlock with biometrics'),
                    ),
                  TextButton(
                    onPressed: state.busy ? null : widget.onForgotPin,
                    style: TextButton.styleFrom(foregroundColor: accessMuted),
                    child: const Text('Forgot PIN?'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _key(int row, int column, bool disabled) {
    if (row == 3 && column == 0) return const SizedBox(height: 64);
    if (row == 3 && column == 2) {
      return PinKey(
        label: 'Delete digit',
        color: Colors.transparent,
        onTap: disabled || _digits.isEmpty
            ? null
            : () => setState(
                () => _digits = _digits.substring(0, _digits.length - 1),
              ),
        child: const Icon(Icons.backspace_outlined, color: accessMuted),
      );
    }
    final digit = row == 3 ? 0 : row * 3 + column + 1;
    return PinKey(
      label: '$digit',
      onTap: disabled ? null : () => _add('$digit'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$digit',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
          if (widget.creating && _letters[digit].isNotEmpty)
            Text(
              _letters[digit],
              style: const TextStyle(
                fontSize: 9,
                color: accessMuted,
                letterSpacing: 1.5,
              ),
            ),
        ],
      ),
    );
  }
}
