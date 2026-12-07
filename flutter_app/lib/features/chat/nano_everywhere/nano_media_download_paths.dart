part of 'nano_media_downloader.dart';

/// Resuelve la raíz de descargas cuando el búho corre en escritorio.
///
/// Prioriza `<Escritorio>/NanoAI` porque el usuario ve el archivo al terminar.
/// Si el Escritorio no existe usa Descargas y, como último respaldo escribible,
/// la carpeta personal; el temporal del sistema queda solo como emergencia.
/// No crea carpetas padre ajenas: exige que existan antes de escribir dentro.
Future<String> _defaultDownloadRoot() async {
  if (Platform.isAndroid || Platform.isIOS) {
    // En móvil el destino real lo decide el descargador nativo del sistema.
    return p.join(Directory.systemTemp.path, 'NanoAI');
  }
  final home = _homeDirectory();
  for (final name in const ['Desktop', 'Escritorio']) {
    final desktop = home == null ? null : p.join(home, name);
    if (desktop != null && await _isDirectory(desktop)) {
      return p.join(desktop, 'NanoAI');
    }
  }
  final downloads = await _downloadsDirectory();
  if (downloads != null) return p.join(downloads, 'NanoAI');
  if (home != null && await _isDirectory(home)) return p.join(home, 'NanoAI');
  return p.join(Directory.systemTemp.path, 'NanoAI');
}

/// Carpeta personal del usuario: `USERPROFILE` en Windows, `HOME` en Unix.
String? _homeDirectory() {
  for (final key in const ['USERPROFILE', 'HOME']) {
    final value = Platform.environment[key]?.trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

/// `getDownloadsDirectory` requiere plugin de escritorio; si falla o no está
/// registrado se ignora para no romper la descarga con una excepción.
Future<String?> _downloadsDirectory() async {
  try {
    final directory = await getDownloadsDirectory();
    final path = directory?.path.trim();
    return path == null || path.isEmpty ? null : path;
  } on Object {
    return null;
  }
}

/// Comprueba existencia sin propagar errores de permisos o discos ausentes.
Future<bool> _isDirectory(String path) async {
  try {
    return await Directory(path).exists();
  } on Object {
    return false;
  }
}
