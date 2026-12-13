import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

void main() {
  testWidgets('centers the spinner and blocks the whole screen while busy', (
    tester,
  ) async {
    var taps = 0;
    Future<void> show({required bool busy}) => tester.pumpWidget(
      MaterialApp(
        home: SealedLoadingOverlay(
          busy: busy,
          child: Scaffold(
            appBar: AppBar(
              actions: [
                IconButton(
                  onPressed: () => taps++,
                  icon: const Icon(Icons.settings),
                ),
              ],
            ),
            body: TextButton(
              onPressed: () => taps++,
              child: const Text('Open vault'),
            ),
          ),
        ),
      ),
    );

    final spinner = find.byType(CircularProgressIndicator);
    final appBarAction = find.byIcon(Icons.settings);
    final bodyAction = find.text('Open vault');

    await show(busy: true);
    expect(tester.getCenter(spinner), tester.getCenter(find.byType(Scaffold)));
    await tester.tap(appBarAction, warnIfMissed: false);
    await tester.tap(bodyAction, warnIfMissed: false);
    expect(taps, 0);

    await show(busy: false);
    expect(spinner, findsNothing);
    await tester.tap(appBarAction);
    await tester.tap(bodyAction);
    expect(taps, 2);
  });
}
