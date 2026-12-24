import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

class VaultGlassNavigation extends StatelessWidget {
  const VaultGlassNavigation({
    super.key,
    required this.selectedIndex,
    required this.children,
  });

  final int selectedIndex;
  final List<Widget> children;

  static final _blur = ImageFilter.blur(sigmaX: 18, sigmaY: 18);
  static const _radius = BorderRadius.all(Radius.circular(34));

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.symmetric(horizontal: 16),
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: _radius,
              boxShadow: [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: _radius,
              child: BackdropFilter(
                filter: _blur,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: const BoxDecoration(
                    borderRadius: _radius,
                    border: Border.fromBorderSide(
                      BorderSide(color: Color(0x408AD9AE)),
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xB32D3D35), Color(0xCD141B17)],
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final slot = constraints.maxWidth / children.length;
                            return Stack(
                              children: [
                                Positioned.fill(
                                  child: _GlassSelection(
                                    index: selectedIndex,
                                    slot: slot,
                                  ),
                                ),
                                Row(children: children),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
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

class _GlassSelection extends StatelessWidget {
  const _GlassSelection({required this.index, required this.slot});

  final int index;
  final double slot;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: TweenAnimationBuilder<double>(
      tween: Tween<double>(end: index.toDouble()),
      duration: SealedMotion.duration(
        context,
        const Duration(milliseconds: 330),
      ),
      curve: Curves.easeInOutCubic,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(26)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x4F80F0BA), Color(0x1928A96C)],
          ),
          border: Border.fromBorderSide(BorderSide(color: Color(0x568BE8B8))),
        ),
      ),
      builder: (_, position, child) {
        final stretch = 8 * math.sin(math.pi * (position % 1));
        return Stack(
          children: [
            Positioned(
              left: slot * position + 2 - stretch / 2,
              top: 2,
              bottom: 2,
              width: slot - 4 + stretch,
              child: child!,
            ),
          ],
        );
      },
    ),
  );
}
