import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native PIN derivation matches an existing vault verifier', (
    _,
  ) async {
    final verifier = await const MethodChannel('sealed/pin_crypto')
        .invokeMethod<Uint8List>('derive', {
          'pin': '123456',
          'salt': Uint8List.fromList(List<int>.generate(16, (index) => index)),
          'iterations': 600000,
        });
    expect(
      verifier!.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
      '93922e39f17be3ac82ee49e41b689b2f825ffcb9b18c64406350c92b4fa3c59c',
    );
  });
}
