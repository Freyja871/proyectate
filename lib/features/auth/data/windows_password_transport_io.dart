import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'windows_password_transport.dart';

bool get windowsPasswordTransportAvailable => Platform.isWindows;

/// Credentials and replies travel only through the child's anonymous pipes.
/// Arguments contain constant code, never a password, token or request body.
Future<WindowsPasswordReply> sendPasswordWithWindows({
  required Uri endpoint,
  required String publicKey,
  required List<int> bodyBytes,
  String? promptForEmail,
}) async {
  if (!Platform.isWindows) {
    return const WindowsPasswordReply(localCode: 'windows_not_available');
  }
  Process? child;
  try {
    final scriptBytes = ByteData(_windowsHttpScript.length * 2);
    for (var i = 0; i < _windowsHttpScript.length; i++) {
      scriptBytes.setUint16(
        i * 2,
        _windowsHttpScript.codeUnitAt(i),
        Endian.little,
      );
    }
    final windowsRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    child = await Process.start(
      '$windowsRoot\\System32\\WindowsPowerShell\\v1.0\\powershell.exe',
      [
        '-NoLogo',
        '-NoProfile',
        '-NonInteractive',
        '-WindowStyle',
        'Hidden',
        '-EncodedCommand',
        base64Encode(scriptBytes.buffer.asUint8List()),
      ],
      runInShell: false,
    );
    final output = child.stdout.transform(utf8.decoder).join();
    // Always drain stderr, but never expose it: it could include response data.
    final errors = child.stderr.drain<void>();
    child.stdin.writeln(
      base64Encode(
        utf8.encode(
          jsonEncode({
            'url': endpoint.toString(),
            'apikey': publicKey,
            'body': base64Encode(bodyBytes),
            'prompt_email': promptForEmail,
          }),
        ),
      ),
    );
    await child.stdin.close();
    // Prompt mode gives the person time to type in Windows' own credential UI.
    final duration = Duration(seconds: promptForEmail == null ? 35 : 180);
    final result = await Future.wait<Object?>([
      output,
      errors,
      child.exitCode,
    ]).timeout(duration);
    if (result[2] != 0) {
      return const WindowsPasswordReply(localCode: 'windows_client_failed');
    }
    final decoded = jsonDecode((result[0] as String).trim());
    if (decoded is! Map<String, dynamic>) throw const FormatException();
    final status = decoded['status'];
    return WindowsPasswordReply(
      statusCode: status is int && status >= 100 && status <= 599
          ? status
          : null,
      bodyBytes: decoded['body'] is String
          ? base64Decode(decoded['body'] as String)
          : const [],
      requestId: _safeCode(decoded['request_id']),
      localCode: _safeCode(decoded['local_code']),
    );
  } on TimeoutException {
    return const WindowsPasswordReply(localCode: 'windows_client_timeout');
  } catch (_) {
    return const WindowsPasswordReply(localCode: 'windows_client_unavailable');
  } finally {
    // A finished child ignores kill; a timed-out prompt/request is terminated.
    child?.kill();
  }
}

String? _safeCode(Object? value) =>
    value is String && RegExp(r'^[A-Za-z0-9_-]{1,160}$').hasMatch(value)
    ? value
    : null;

// Same .NET HTTP stack as Comprobar-Acceso-CRIPH.ps1. The supplied JSON bytes
// are posted verbatim, so there is no second capture or password conversion.
const _windowsHttpScript = r'''
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
$client = $null
$request = $null
$response = $null
$inputData = $null
$body = $null
try {
    Add-Type -AssemblyName System.Net.Http
    $inputData = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::In.ReadToEnd().Trim())) | ConvertFrom-Json
    $endpoint = [uri]$inputData.url
    if ($endpoint.AbsoluteUri -cne 'https://gktulwsunmrkonwwhgug.supabase.co/auth/v1/token?grant_type=password') { throw 'endpoint' }
    $body = [Convert]::FromBase64String([string]$inputData.body)
    if ($null -ne $inputData.prompt_email) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class CriphCredentialInput {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct Info {
        public int Size;
        public IntPtr Parent;
        public string Message;
        public string Caption;
        public IntPtr Banner;
    }
    [DllImport("credui.dll", CharSet = CharSet.Unicode)]
    private static extern int CredUIPromptForCredentialsW(
        ref Info info, string target, IntPtr context, int error,
        StringBuilder user, int userSize, StringBuilder password,
        int passwordSize, ref bool save, int flags);
    public static string Read(string email) {
        var info = new Info();
        info.Size = Marshal.SizeOf(typeof(Info));
        info.Caption = "Acceso a CRIPH";
        info.Message = "Escribe la contrasena de tu cuenta de CRIPH. No es tu PIN de Windows.";
        var user = new StringBuilder(email, 514);
        var password = new StringBuilder(257);
        bool save = false;
        try {
            int result = CredUIPromptForCredentialsW(ref info,
                "gktulwsunmrkonwwhgug.supabase.co", IntPtr.Zero, 0,
                user, user.Capacity, password, password.Capacity, ref save,
                0x40000 | 0x00002 | 0x00080 | 0x100000);
            if (result == 1223) return null;
            if (result != 0) throw new InvalidOperationException();
            return password.ToString();
        } finally {
            for (int i = 0; i < password.Length; i++) password[i] = '\0';
            password.Clear();
        }
    }
}
'@
        $secret = [CriphCredentialInput]::Read([string]$inputData.prompt_email)
        if ($null -eq $secret) {
            [Console]::Out.Write('{"local_code":"cancelled"}')
            return
        }
        $body = [Text.Encoding]::UTF8.GetBytes((@{ email = [string]$inputData.prompt_email; password = $secret } | ConvertTo-Json -Compress))
        $secret = $null
    }
    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $client = New-Object System.Net.Http.HttpClient -ArgumentList $handler
    $client.Timeout = [TimeSpan]::FromSeconds(25)
    $request = New-Object System.Net.Http.HttpRequestMessage -ArgumentList @([System.Net.Http.HttpMethod]::Post, $endpoint)
    $null = $request.Headers.TryAddWithoutValidation('apikey', [string]$inputData.apikey)
    $request.Content = New-Object System.Net.Http.ByteArrayContent -ArgumentList (,$body)
    $request.Content.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse('application/json; charset=utf-8')
    $response = $client.SendAsync($request).GetAwaiter().GetResult()
    $bytes = $response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
    $requestId = $null
    foreach ($header in @('sb-request-id', 'x-request-id')) {
        if ($response.Headers.Contains($header)) {
            $candidate = [string]($response.Headers.GetValues($header) | Select-Object -First 1)
            if ($candidate -match '^[A-Za-z0-9_-]{1,160}$') { $requestId = $candidate }
            break
        }
    }
    # stdout is a private process pipe consumed by CRIPH, never a user log.
    [Console]::Out.Write((@{ status = [int]$response.StatusCode; body = [Convert]::ToBase64String($bytes); request_id = $requestId } | ConvertTo-Json -Compress))
}
catch {
    # No exception text, request body, password or token may reach error output.
    [Console]::Out.Write('{"local_code":"windows_client_failed"}')
}
finally {
    if ($response) { $response.Dispose() }
    if ($request) { $request.Dispose() }
    if ($client) { $client.Dispose() }
    if ($body) { [Array]::Clear($body, 0, $body.Length) }
    $secret = $null
    $inputData = $null
    $bytes = $null
}
''';
