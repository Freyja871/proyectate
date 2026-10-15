import 'dart:io';

Future<String> defaultPrescriptionPath(String fileName) async {
  final home = Platform.environment['USERPROFILE'];
  if (home == null || home.isEmpty) {
    throw const FileSystemException(
      'No se pudo identificar la carpeta del usuario de Windows.',
    );
  }
  final downloads = Directory('$home${Platform.pathSeparator}Downloads');
  final folder = await downloads.exists() ? downloads.path : home;
  return '$folder${Platform.pathSeparator}$fileName';
}

Future<bool> prescriptionFileExists(String path) async {
  final file = File(path);
  if (!await file.parent.exists()) {
    throw FileSystemException('La carpeta de destino no existe.', file.parent.path);
  }
  return file.exists();
}
