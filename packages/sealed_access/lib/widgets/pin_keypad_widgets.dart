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
            Icon(Icons.shield_outlined, size: 16, color: accessEmerald),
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
