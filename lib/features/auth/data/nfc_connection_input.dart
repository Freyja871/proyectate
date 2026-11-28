int? parseNfcBridgePort(String input) {
  final text = input.trim();
  final number = int.tryParse(text);
  if (number != null) return number >= 1024 && number <= 65535 ? number : null;
  final uri = Uri.tryParse(text.contains('://') ? text : 'http://$text');
  if (uri == null ||
      uri.scheme != 'http' ||
      !uri.hasPort ||
      !{'localhost', '127.0.0.1', '::1'}.contains(uri.host) ||
      uri.userInfo.isNotEmpty ||
      (uri.path.isNotEmpty && uri.path != '/') ||
      uri.hasQuery ||
      uri.hasFragment) {
    return null;
  }
  final port = uri.port;
  return port >= 1024 && port <= 65535 ? port : null;
}
