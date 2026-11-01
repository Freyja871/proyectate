export 'windows_password_transport_stub.dart'
    if (dart.library.io) 'windows_password_transport_io.dart';

class WindowsPasswordReply {
  final int? statusCode;
  final List<int> bodyBytes;
  final String? requestId;
  final String? localCode;

  const WindowsPasswordReply({
    this.statusCode,
    this.bodyBytes = const [],
    this.requestId,
    this.localCode,
  });
}
