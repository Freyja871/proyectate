import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/core/files/app_file_saver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Android guarda PDF e ICS mediante el selector de documentos del sistema',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <MethodCall>[];
      const channel = MethodChannel('criph/documents');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return true;
          });
      expect(
        await saveAppFile(Uint8List.fromList([1, 2]), 'preparacion.pdf', 'pdf'),
        isTrue,
      );
      expect(
        await saveAppFile(Uint8List.fromList([3, 4]), 'cita.ics', 'ics'),
        isTrue,
      );
      expect((calls[0].arguments as Map)['mime'], 'application/pdf');
      expect((calls[1].arguments as Map)['mime'], 'text/calendar');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => false);
      expect(await saveAppFile(Uint8List(0), 'cancelado.pdf', 'pdf'), isFalse);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
