import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../store/access_bloc.dart';
import '../utils/access_dispatch.dart';
import '../widgets/access_layout.dart';
import '../utils/access_colors.dart';
import '../widgets/access_feature_card.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _step = 0;
  bool _advancing = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_advancing ||
        !_pages.hasClients ||
        _pages.position.isScrollingNotifier.value) {
      return;
    }
    if (_step == 2) {
      dispatchAccess(context, AccessAction.beginSetup);
      return;
    }
    final next = _step + 1;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(next);
      return;
    }
    _advancing = true;
    try {
      await _pages.animateToPage(
        next,
        duration: const Duration(milliseconds: 290),
        curve: SealedMotion.settling,
      );
    } finally {
      _advancing = false;
    }
  }

  Widget _content(int step) {
    final copy = switch (step) {
      0 => const AccessCopy(
        'Your files never leave your device',
        'Store photos, videos, and sensitive documents locally. No accounts, no cloud sync, and no external servers.',
      ),
      1 => const AccessCopy(
        'Protected by PIN & biometrics',
        'Lock your vault with a 6-digit PIN, optional Face ID or fingerprint unlock, and app-switcher protection.',
      ),
      _ => const AccessCopy(
        'Privacy built for real-world moments',
        'Keep an alternate space with a separate PIN and save a local recovery code for your main vault.',
      ),
    };
    return Column(
      children: [
        if (step == 0)
          const AccessEmblem(Icons.smartphone, ornament: Icons.wifi_off)
        else if (step == 1)
          const AccessEmblem(Icons.face_unlock_outlined)
        else ...[
          const AccessFeatureCard(
            Icons.layers_outlined,
            'Decoy Vault',
            'Open an alternate space with a secondary PIN',
          ),
          const SizedBox(height: 12),
          const AccessFeatureCard(
            Icons.key_outlined,
            'Local Recovery',
            'Reset your PIN with a saved recovery code',
          ),
        ],
        const SizedBox(height: 32),
        copy,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 393),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      label: 'Step ${_step + 1} of 3',
                      child: Row(
                        children: [
                          for (var index = 0; index < 3; index++)
                            AnimatedContainer(
                              curve: SealedMotion.settling,
                              duration: SealedMotion.duration(
                                context,
                                SealedMotion.change,
                              ),
                              margin: const EdgeInsets.only(right: 6),
                              width: index == _step ? 24 : 8,
                              height: 4,
                              decoration: BoxDecoration(
                                color: index <= _step
                                    ? accessEmerald
                                    : accessBorder,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_step < 2)
                      TextButton(
                        onPressed: () =>
                            dispatchAccess(context, AccessAction.beginSetup),
                        child: const Text('Skip'),
                      )
                    else
                      const SizedBox(
                        height: 48,
                        child: Center(
                          child: Text(
                            'Final step',
                            style: TextStyle(color: accessMuted),
                          ),
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: 3,
                    onPageChanged: (step) => setState(() => _step = step),
                    itemBuilder: (_, step) => LayoutBuilder(
                      builder: (_, constraints) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: _content(step),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: _next,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_step == 2 ? 'Set Up Your Vault' : 'Continue'),
                      if (_step < 2) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward, size: 18),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
