import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/supabase_config.dart';
import 'windows_password_transport.dart';

bool get windowsCredentialInputAvailable => windowsPasswordTransportAvailable;

/// Uses the same UTF-8 password request as the standalone access diagnostic.
/// Supabase still validates the credentials and the returned access token.
Future<AuthResponse> signInCriphWithPassword({
  required String email,
  required String password,
  bool useWindowsPrompt = false,
}) async {
  final normalizedEmail = email.trim().toLowerCase();
  if (normalizedEmail.isEmpty || (!useWindowsPrompt && password.isEmpty)) {
    throw const PasswordSignInException('Escribe tu correo y contraseña.');
  }

  final endpoint = Uri.parse(
    '${SupabaseConfig.url}/auth/v1/token',
  ).replace(queryParameters: {'grant_type': 'password'});
  // Freeze the body once. A Windows comparison receives these very same bytes.
  final requestBytes = utf8.encode(
    jsonEncode({'email': normalizedEmail, 'password': password}),
  );
  late final _PasswordReply reply;
  try {
    reply = await _sendPasswordRequest(
      endpoint,
      requestBytes,
      promptForEmail: useWindowsPrompt ? normalizedEmail : null,
    );
  } on TimeoutException {
    throw const PasswordSignInException(
      'El servicio tardó demasiado en responder. Intenta de nuevo.',
    );
  } on http.ClientException {
    throw const PasswordSignInException(
      'No se pudo conectar con el servicio de acceso. Revisa tu conexión.',
    );
  }
  final response = reply.response;

  // Only response metadata is logged. Never log credentials, bodies or tokens.
  final requestId = _safeValue(
    response.headers['sb-request-id'] ?? response.headers['x-request-id'],
  );
  Map<String, dynamic>? data;
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) data = decoded;
  } on FormatException {
    // Handle malformed and non-JSON responses without exposing the body.
  }
  final code = _safeValue(
    data?['error_code'] ?? data?['code'] ?? data?['error'],
  );
  if (kDebugMode) {
    debugPrint(
      'CRIPH Auth | ${endpoint.host} | HTTP ${response.statusCode} | '
      'code=${code ?? '-'} | request=${requestId ?? '-'}',
    );
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw PasswordSignInException(
      _accessErrorMessage(response.statusCode, code),
      statusCode: response.statusCode,
      code: code,
      requestId: requestId,
      accountEmail: normalizedEmail,
      transportDetails: reply.details,
    );
  }

  final accessToken = data?['access_token'];
  final refreshToken = data?['refresh_token'];
  final user = data?['user'];
  if (accessToken is! String ||
      accessToken.isEmpty ||
      refreshToken is! String ||
      refreshToken.isEmpty ||
      user is! Map<String, dynamic> ||
      user['id'] is! String ||
      user['email'] is! String ||
      (user['email'] as String).toLowerCase() != normalizedEmail) {
    throw PasswordSignInException(
      'El servicio no devolvió una sesión válida para esta cuenta.',
      statusCode: response.statusCode,
      code: 'invalid_session_response',
      requestId: requestId,
      accountEmail: normalizedEmail,
      transportDetails: reply.details,
    );
  }

  try {
    // setSession validates the access token through Auth.getUser, then emits
    // signedIn and uses the existing secure storage and automatic renewal.
    final result = await Supabase.instance.client.auth.setSession(
      refreshToken,
      accessToken: accessToken,
    );
    if (result.user?.id != user['id'] || result.session == null) {
      throw const PasswordSignInException(
        'La cuenta fue validada, pero no se pudo abrir su sesión.',
        code: 'session_not_opened',
      );
    }
    return result;
  } on AuthException catch (error) {
    if (kDebugMode) {
      debugPrint(
        'CRIPH Auth | credentials=accepted | session=failed | '
        'code=${_safeValue(error.code) ?? '-'} | '
        'HTTP=${_safeValue(error.statusCode) ?? '-'}',
      );
    }
    throw PasswordSignInException(
      'La cuenta fue validada, pero no se pudo abrir su sesión. '
      'Comprueba la conexión y vuelve a intentarlo.',
      code: 'session_not_opened',
      requestId: requestId,
      accountEmail: normalizedEmail,
      transportDetails: reply.details,
    );
  }
}

class _PasswordReply {
  final http.Response response;
  final String details;

  const _PasswordReply(this.response, this.details);
}

Future<_PasswordReply> _sendPasswordRequest(
  Uri endpoint,
  List<int> requestBytes, {
  String? promptForEmail,
}) async {
  http.Response? dartResponse;
  final details = <String>[];
  if (promptForEmail == null) {
    final client = http.Client();
    try {
      final request = http.Request('POST', endpoint)
        ..followRedirects = false
        ..headers.addAll({
          'apikey': SupabaseConfig.publishableKey,
          'Content-Type': 'application/json; charset=utf-8',
        })
        ..bodyBytes = requestBytes;
      dartResponse = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 25));
    } finally {
      client.close();
    }
    details.add(_responseDetails('Dart', dartResponse));
    final data = _responseData(dartResponse);
    // One controlled comparison, only for the rejection being investigated.
    // Other errors (rate limits, server failures, etc.) must not be retried.
    if (!windowsPasswordTransportAvailable ||
        dartResponse.statusCode != 400 ||
        data?['error_code'] != 'invalid_credentials' &&
            data?['code'] != 'invalid_credentials') {
      return _PasswordReply(dartResponse, details.join('\n'));
    }
    details.add('Comparación: mismos bytes de correo y contraseña.');
  } else {
    details.add('Entrada: ventana de credenciales de Windows.');
  }

  final windows = await sendPasswordWithWindows(
    endpoint: endpoint,
    publicKey: SupabaseConfig.publishableKey,
    bodyBytes: requestBytes,
    promptForEmail: promptForEmail,
  );
  if (windows.localCode == 'cancelled') {
    throw const PasswordSignInCancelled();
  }
  if (windows.statusCode == null) {
    details.add('Windows/.NET: ${windows.localCode ?? 'sin_respuesta'}');
    if (dartResponse != null) {
      return _PasswordReply(dartResponse, details.join('\n'));
    }
    throw PasswordSignInException(
      'No se pudo completar el acceso desde Windows.',
      code: windows.localCode,
      accountEmail: promptForEmail,
      transportDetails: details.join('\n'),
    );
  }
  final nativeResponse = http.Response.bytes(
    windows.bodyBytes,
    windows.statusCode!,
    headers: {
      if (windows.requestId != null) 'sb-request-id': windows.requestId!,
    },
  );
  details.add(_responseDetails('Windows/.NET', nativeResponse));
  return _PasswordReply(nativeResponse, details.join('\n'));
}

Map<String, dynamic>? _responseData(http.Response response) {
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

String _responseDetails(String client, http.Response response) {
  final data = _responseData(response);
  final code = _safeValue(
    data?['error_code'] ?? data?['code'] ?? data?['error'],
  );
  final requestId = _safeValue(
    response.headers['sb-request-id'] ?? response.headers['x-request-id'],
  );
  return '$client: HTTP ${response.statusCode}, código ${code ?? '-'}, '
      'solicitud ${requestId ?? '-'}';
}

class PasswordSignInCancelled implements Exception {
  const PasswordSignInCancelled();
}

String? _safeValue(Object? value) {
  if (value is! String) return null;
  return RegExp(r'^[a-zA-Z0-9_-]{1,160}$').hasMatch(value) ? value : null;
}

String _accessErrorMessage(int status, String? code) {
  if (code == 'invalid_credentials') {
    return 'Supabase rechazó esta solicitud de acceso. '
        'Abre Ver detalle para consultar la comprobación.';
  }
  if (code == 'email_not_confirmed') {
    return 'El correo de esta cuenta todavía no está confirmado.';
  }
  if (code == 'user_banned') {
    return 'Esta cuenta está suspendida. Contacta a administración.';
  }
  if (status == 429) {
    return 'Se hicieron demasiados intentos. Espera unos minutos.';
  }
  if (status == 401 || status == 403) {
    return 'El servicio no aceptó la configuración de acceso de la aplicación.';
  }
  if (status >= 500) {
    return 'El servicio de acceso no está disponible. Intenta más tarde.';
  }
  return 'No se pudo iniciar sesión. Comprueba la conexión e intenta de nuevo.';
}

class PasswordSignInException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  final String? requestId;
  final String? accountEmail;
  final String? transportDetails;

  const PasswordSignInException(
    this.message, {
    this.statusCode,
    this.code,
    this.requestId,
    this.accountEmail,
    this.transportDetails,
  });

  String get supportDetails =>
      'Versión: acceso-windows-v2\n'
      'Método: correo y contraseña\n'
      'Proyecto: ${Uri.parse(SupabaseConfig.url).host}\n'
      '${accountEmail == null ? '' : 'Cuenta enviada: $accountEmail\n'}'
      'HTTP: ${statusCode ?? '-'}\n'
      'Código: ${code ?? '-'}\n'
      'Solicitud: ${requestId ?? '-'}\n'
      '${transportDetails == null ? '' : '$transportDetails\n'}'
      'La vinculación NFC no interviene en esta solicitud.';

  @override
  String toString() => message;
}
