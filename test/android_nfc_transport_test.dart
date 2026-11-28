import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/nfc/data/android_nfc_reader.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

void main() {
  const channel = MethodChannel('criph/nfc');
  var scanId = 0;
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'start') {
            scanId = (call.arguments as Map)['scanId'] as int;
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    channel.setMethodCallHandler(null);
  });

  Future<void> tag(WidgetTester tester, int id) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'criph/nfc',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('tag', {'uid': '11223344', 'scanId': id}),
      ),
      (_) {},
    );
    await tester.pump();
  }

  testWidgets('El lector descarta un evento de una lectura anterior', (
    tester,
  ) async {
    final reader = AndroidNfcReader();
    var complete = false;
    final result = reader.readOnce().then((uid) {
      complete = true;
      return uid;
    });
    await tester.pump();
    await tag(tester, scanId - 1);
    expect(complete, isFalse);
    await tag(tester, scanId);
    expect(await result, '11223344');
    await reader.cancel();
  });
  testWidgets('Cancelar el lector termina la espera sin conceder una lectura', (
    tester,
  ) async {
    final reader = AndroidNfcReader();
    final result = reader.readOnce();
    final expected = expectLater(result, throwsA(isA<NfcReadCancelled>()));
    await tester.pump();
    await reader.cancel();
    await expected;
  });
}
