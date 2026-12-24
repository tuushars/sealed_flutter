import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../utils/access_colors.dart';

class PinKey extends StatelessWidget {
  const PinKey({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.color = accessPanel,
  });
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    enabled: onTap != null,
    child: SealedPress(
      enabled: onTap != null,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: color == Colors.transparent
                ? Colors.transparent
                : accessBorder,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 64,
            child: Center(child: ExcludeSemantics(child: child)),
          ),
        ),
      ),
    ),
  );
}

class VaultBadge extends StatelessWidget {
  const VaultBadge({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: accessPanel,
        border: Border.all(color: accessBorder),
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SealedReveal(
              child: Icon(
                Icons.shield_outlined,
                size: 16,
                color: accessEmerald,
              ),
            ),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Personal Vault · Local Only',
                style: TextStyle(color: accessMuted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class AccessRoundIcon extends StatelessWidget {
  const AccessRoundIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    style: IconButton.styleFrom(
      backgroundColor: accessPanel,
      side: const BorderSide(color: accessBorder),
    ),
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

class PinLockEmblem extends StatelessWidget {
  const PinLockEmblem({super.key, this.feedback = 0});

  final int feedback;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return _tile(1, 0);

    final entering = feedback == 0;
    return TweenAnimationBuilder<double>(
      key: ValueKey(feedback),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: entering ? 650 : 280),
      curve: entering ? Curves.easeInOutCubic : Curves.linear,
      builder: (_, progress, _) {
        final pulse = entering ? 1 - progress : 1 - (2 * progress - 1).abs();
        return _tile(entering ? progress : 1, pulse);
      },
    );
  }

  Widget _tile(double closure, double pulse) => SizedBox.square(
    dimension: 64,
    child: Transform.scale(
      scale: 1 + .16 * pulse,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(accessPanel, accessMint, pulse),
          border: Border.all(
            color: Color.lerp(accessBorder, accessEmerald, pulse)!,
          ),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Center(
          child: CustomPaint(
            size: const Size.square(28),
            painter: _PinLockPainter(closure),
          ),
        ),
      ),
    ),
  );
}

class _PinLockPainter extends CustomPainter {
  const _PinLockPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = accessEmerald
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final shackle = Path()
      ..moveTo(0, 0)
      ..lineTo(0, -4)
      ..cubicTo(0, -11, 11, -11, 11, -4)
      ..lineTo(11, 0);
    canvas.save();
    canvas.translate(8.5, 13);
    canvas.rotate(-0.65 * (1 - progress));
    canvas.drawPath(shackle, stroke);
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(5, 13, 23, 25),
        const Radius.circular(3),
      ),
      stroke,
    );
    canvas.drawLine(const Offset(14, 18), const Offset(14, 20), stroke);
  }

  @override
  bool shouldRepaint(_PinLockPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
