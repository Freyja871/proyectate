import 'windows_password_transport.dart';

bool get windowsPasswordTransportAvailable => false;

Future<WindowsPasswordReply> sendPasswordWithWindows({
  required Uri endpoint,
  required String publicKey,
  required List<int> bodyBytes,
  String? promptForEmail,
}) async => const WindowsPasswordReply(localCode: 'windows_not_available');
