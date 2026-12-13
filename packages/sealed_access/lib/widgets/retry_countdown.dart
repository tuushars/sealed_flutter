import 'dart:async';

import 'package:material_ui/material_ui.dart';

class RetryCountdown extends StatefulWidget {
  const RetryCountdown({
    super.key,
    required this.deadline,
    required this.nowMilliseconds,
    required this.builder,
  });

  final int deadline;
  final int Function() nowMilliseconds;
  final Widget Function(int seconds) builder;

  @override
  State<RetryCountdown> createState() => _RetryCountdownState();
}

class _RetryCountdownState extends State<RetryCountdown> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _timer?.cancel();
    final remaining = widget.deadline - widget.nowMilliseconds();
    if (remaining <= 0) return widget.builder(0);

    final seconds = (remaining + 999) ~/ 1000;
    _timer = Timer(
      Duration(milliseconds: remaining - (seconds - 1) * 1000),
      () => setState(() {}),
    );
    return widget.builder(seconds);
  }
}
