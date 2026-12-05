import 'package:material_ui/material_ui.dart';

import '../utils/access_colors.dart';

class AccessEmblem extends StatelessWidget {
  const AccessEmblem(
    this.icon, {
    super.key,
    this.ornament,
    this.compact = false,
  });
  final IconData icon;
  final IconData? ornament;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 64.0 : 154.0;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (!compact)
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accessMint.withValues(alpha: 0.28),
                border: Border.all(color: accessBorder),
              ),
            ),
          Container(
            width: compact ? size : 110,
            height: compact ? size : 110,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: accessPanel,
              border: Border.all(color: accessBorder),
            ),
            child: Icon(icon, color: accessEmerald, size: compact ? 28 : 60),
          ),
          if (ornament case final badge?)
            Positioned(
              right: 7,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accessMint,
                  shape: BoxShape.circle,
                  border: Border.all(color: accessBorder),
                ),
                child: Icon(badge, size: 18, color: accessEmerald),
              ),
            ),
        ],
      ),
    );
  }
}

class AccessCopy extends StatelessWidget {
  const AccessCopy(this.title, this.body, {super.key, this.size = 30});
  final String title;
  final String body;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: size,
          height: 1.19,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        body,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, height: 1.5, color: accessMuted),
      ),
    ],
  );
}

class AccessFrame extends StatelessWidget {
  const AccessFrame({
    super.key,
    required this.top,
    required this.center,
    required this.bottom,
  });
  final Widget top;
  final Widget center;
  final Widget bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 393,
                minHeight: constraints.maxHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    top,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: center,
                    ),
                    bottom,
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
