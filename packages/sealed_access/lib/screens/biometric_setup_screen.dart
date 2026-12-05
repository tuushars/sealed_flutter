import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../store/access_bloc.dart';
import '../utils/access_dispatch.dart';
import '../widgets/access_layout.dart';

class BiometricSetupScreen extends StatelessWidget {
  const BiometricSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccessBloc>().state;
    void skip() => dispatchAccess(context, AccessAction.skipBiometrics);
    return AccessFrame(
      top: Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: state.busy ? null : skip,
          child: const Text('Skip for now'),
        ),
      ),
      center: const Column(
        children: [
          AccessEmblem(Icons.face_unlock_outlined),
          SizedBox(height: 32),
          AccessCopy(
            'Enable Face ID or Fingerprint',
            'Unlock Sealed using your device’s built-in biometric sensor. Your PIN is always available.',
            size: 28,
          ),
        ],
      ),
      bottom: Column(
        children: [
          if (state.error case final error?)
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton.icon(
            onPressed: state.busy
                ? null
                : () => dispatchAccess(context, AccessAction.useBiometrics),
            icon: const Icon(Icons.fingerprint),
            label: const Text('Enable Biometrics'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: OutlinedButton(
              onPressed: state.busy ? null : skip,
              child: const Text('Use PIN Only'),
            ),
          ),
        ],
      ),
    );
  }
}
