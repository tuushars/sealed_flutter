import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../store/access_bloc.dart';
import '../utils/access_colors.dart';
import '../utils/access_dispatch.dart';
import '../widgets/access_layout.dart';

class LaunchScreen extends StatefulWidget {
  const LaunchScreen({super.key, required this.onReady});

  final ValueChanged<AccessStage> onReady;

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  )..addStatusListener(_onRevealStatus);

  bool _readyScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
    } else if (_reveal.isDismissed) {
      _reveal.forward();
    }
  }

  void _onRevealStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _openWhenReady();
  }

  void _openWhenReady() {
    if (!_reveal.isCompleted || _readyScheduled) return;
    final stage = context.read<AccessBloc>().state.stage;
    if (stage != AccessStage.onboarding && stage != AccessStage.locked) return;

    _readyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _readyScheduled = false;
      final current = context.read<AccessBloc>().state.stage;
      if (current == AccessStage.onboarding || current == AccessStage.locked) {
        widget.onReady(current);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AccessBloc>().state;
    final failed = state.stage == AccessStage.unavailable;
    _openWhenReady();

    return AccessFrame(
      top: const SizedBox(height: 28),
      center: AnimatedBuilder(
        animation: _reveal,
        builder: (context, _) {
          final progress = failed ? 1.0 : _reveal.value;
          return Column(
            children: [
              SizedBox.square(
                dimension: 116,
                child: CustomPaint(
                  painter: _ShieldPainter(
                    const Interval(
                      0,
                      .68,
                      curve: Curves.easeOutCubic,
                    ).transform(progress),
                  ),
                  child: Center(
                    child: Opacity(
                      opacity: const Interval(
                        .48,
                        .83,
                        curve: Curves.easeOut,
                      ).transform(progress),
                      child: const Icon(
                        Icons.lock_outline,
                        color: accessEmerald,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Opacity(
                opacity: const Interval(
                  .59,
                  1,
                  curve: Curves.easeOut,
                ).transform(progress),
                child: const AccessCopy(
                  'Sealed',
                  'Local-first personal storage',
                  size: 28,
                ),
              ),
            ],
          );
        },
      ),
      bottom: failed
          ? Column(
              children: [
                Text(state.error ?? '', textAlign: TextAlign.center),
                FilledButton(
                  onPressed: state.busy
                      ? null
                      : () => dispatchAccess(context, AccessAction.start),
                  child: const Text('Try again'),
                ),
              ],
            )
          : AnimatedBuilder(
              animation: _reveal,
              builder: (context, child) => Column(
                children: [
                  if (_reveal.isCompleted && state.stage == AccessStage.loading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Opening Sealed',
                        ),
                      ),
                    ),
                  child!,
                ],
              ),
              child: const Text(
                'Stored only on this device',
                textAlign: TextAlign.center,
                style: TextStyle(color: accessMuted),
              ),
            ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final shield = Path()
      ..moveTo(50, 8)
      ..cubicTo(62, 17, 75, 22, 85, 24)
      ..lineTo(85, 46)
      ..cubicTo(85, 67, 72, 82, 50, 92)
      ..cubicTo(28, 82, 15, 67, 15, 46)
      ..lineTo(15, 24)
      ..cubicTo(25, 22, 38, 17, 50, 8)
      ..close();

    canvas.drawPath(shield, Paint()..color = accessMint.withValues(alpha: .4));
    final outline = Paint()
      ..color = accessEmerald
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final measure = shield.computeMetrics().first;
    canvas.drawPath(measure.extractPath(0, measure.length * progress), outline);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShieldPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
