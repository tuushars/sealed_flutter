import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

void main() {
  Future<void> mount(
    WidgetTester tester,
    VoidCallback onTap, {
    bool reduceMotion = false,
  }) => tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SealedPress(
            child: InkWell(
              onTap: onTap,
              child: const SizedBox(
                width: 120,
                height: 64,
                child: Center(child: Text('Open vault')),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  final label = find.text('Open vault');
  final transform = find.descendant(
    of: find.byType(SealedPress),
    matching: find.byType(Transform),
  );

  testWidgets('press feedback keeps the hit area and fires the action once', (
    tester,
  ) async {
    var taps = 0;
    await mount(tester, () => taps++);
    final hitArea = tester.getRect(find.byType(InkWell));
    final press = await tester.startGesture(
      Offset(hitArea.right - 1, hitArea.center.dy),
    );
    await tester.pump();
    await tester.pump(SealedMotion.pressIn);
    expect(
      tester.widget<Transform>(transform).transform.storage[0],
      closeTo(0.96, 0.001),
    );
    expect(tester.getRect(find.byType(SealedPress)), hitArea);
    await press.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.widget<Transform>(transform).transform.storage[0], 1);
  });

  testWidgets(
    'cancelled gestures release the animation without triggering the action',
    (tester) async {
      var taps = 0;
      await mount(tester, () => taps++);
      final press = await tester.startGesture(tester.getCenter(label));
      await tester.pump();
      await tester.pump(SealedMotion.pressIn);
      await press.cancel();
      await tester.pumpAndSettle();
      expect(taps, 0);
      expect(tester.widget<Transform>(transform).transform.storage[0], 1);
    },
  );

  testWidgets(
    'a quick tap leaves visible feedback without delaying the action',
    (tester) async {
      var taps = 0;
      await mount(tester, () => taps++);
      await tester.tap(label);
      expect(taps, 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(
        tester.widget<Transform>(transform).transform.storage[0],
        lessThan(1),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Transform>(transform).transform.storage[0], 1);
    },
  );

  testWidgets('Reduce Motion skips scaling and keeps the tap active', (
    tester,
  ) async {
    var taps = 0;
    await mount(tester, () => taps++, reduceMotion: true);
    final press = await tester.startGesture(tester.getCenter(label));
    await tester.pump();
    await tester.pump(SealedMotion.pressIn);
    expect(transform, findsNothing);
    await press.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
  });
}
