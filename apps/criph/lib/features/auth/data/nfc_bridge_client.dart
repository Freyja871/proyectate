import 'dart:convert';

import 'package:http/http.dart' as http;

class NfcBridgeException implements Exception {
  const NfcBridgeException(this.message);
  final String message;
  @override
  String toString() => message;
}

class NfcBridgeClient {
  NfcBridgeClient({required this.port, required this.apiKey});
  final int port;
  final String apiKey;
  final _client = http.Client();

  Future<Map<String, dynamic>> _get(String path, [String? query]) async {
    try {
      final response = await _client
          .get(
            Uri(
              scheme: 'http',
              host: '127.0.0.1',
              port: port,
              path: '/api/v1/$path',
              query: query,
            ),
            headers: {'X-API-Key': apiKey},
          )
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 401) {
        throw const NfcBridgeException(
          'La API key no coincide con NFC Bridge.',
        );
      }
      if (response.statusCode != 200) {
        throw NfcBridgeException('El puente respondió ${response.statusCode}.');
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) throw const FormatException();
      return data;
    } on NfcBridgeException {
      rethrow;
    } catch (_) {
      throw const NfcBridgeException(
        'Sin conexión con NFC Bridge. Abre el puente e inicia la API local.',
      );
    }
  }

  Future<Map<String, dynamic>> health() => _get('health');
  Future<Map<String, dynamic>> scans(int after) =>
      _get('scans', 'after=$after');
  void close() => _client.close();
}
