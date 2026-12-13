import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../store/access_bloc.dart';
import '../utils/access_dispatch.dart';
import '../widgets/access_layout.dart';
import '../utils/access_colors.dart';

class LaunchScreen extends StatelessWidget {
  const LaunchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccessBloc>().state;
    return SealedLoadingOverlay(
      busy: state.busy || state.stage == AccessStage.loading,
      semanticsLabel: 'Opening Sealed',
      child: AccessFrame(
        top: const SizedBox(height: 28),
        center: const Column(
          children: [
            AccessEmblem(Icons.shield_outlined, ornament: Icons.lock_outline),
            SizedBox(height: 32),
            AccessCopy('Sealed', 'Local-first personal storage', size: 28),
          ],
        ),
        bottom: state.stage == AccessStage.unavailable
            ? Column(
                children: [
                  Text(state.error ?? '', textAlign: TextAlign.center),
                  FilledButton(
                    onPressed: () =>
                        dispatchAccess(context, AccessAction.start),
                    child: const Text('Try again'),
                  ),
                ],
              )
            : const Column(
                children: [
                  Text(
                    'Stored only on this device',
                    style: TextStyle(color: accessMuted),
                  ),
                ],
              ),
      ),
    );
  }
}
