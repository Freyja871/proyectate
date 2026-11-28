import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android uses the system document picker; desktop keeps file_selector.
Future<bool> saveAppFile(Uint8List bytes, String name, String extension) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return await const MethodChannel(
          'criph/documents',
        ).invokeMethod<bool>('save', {
          'bytes': bytes,
          'name': name,
          'mime': switch (extension) {
            'pdf' => 'application/pdf',
            'ics' => 'text/calendar',
            'json' => 'application/json',
            _ => 'application/octet-stream',
          },
        }) ==
        true;
  }
  final location = await getSaveLocation(
    suggestedName: name,
    acceptedTypeGroups: [
      XTypeGroup(label: extension.toUpperCase(), extensions: [extension]),
    ],
  );
  if (location == null) return false;
  await XFile.fromData(bytes, name: name).saveTo(location.path);
  return true;
}
