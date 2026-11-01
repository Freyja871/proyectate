import 'dart:convert';
import 'dart:io';

Future<Map<String, dynamic>?> readNfcBridgeSettings() async {
  if (!Platform.isWindows) return null;
  final root = Platform.environment['LOCALAPPDATA'];
  if (root == null) return null;
  final file = File(
    '$root${Platform.pathSeparator}NfcBridge${Platform.pathSeparator}settings.json',
  );
  if (!await file.exists()) return null;
  final data = jsonDecode(await file.readAsString());
  if (data is! Map<String, dynamic> ||
      data['Port'] is! int ||
      data['ApiKey'] is! String) {
    return null;
  }
  return {'port': data['Port'], 'apiKey': data['ApiKey']};
}
