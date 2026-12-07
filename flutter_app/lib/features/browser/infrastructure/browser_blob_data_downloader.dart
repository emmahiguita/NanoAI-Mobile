// browser_blob_data_downloader.dart — Descarga segura de esquemas `blob:` y `data:`.
//
// QUÉ HACE:
// Materializa descargas generadas en el cliente web (`URL.createObjectURL` / `blob:` y `data:`)
// dentro de la carpeta durable `nano_downloads` con límite estricto de memoria (32 MiB).
//
// CÓMO FUNCIONA:
// Para `data:` decodifica `UriData`; para `blob:` lee el objeto desde el contexto JS del
// WebView (`fetch` + `FileReader.readAsDataURL`) y decodifica Base64 en un `Isolate` secundario.
//
// POR QUÉ EXISTE:
// Permite exportar CSV, JSON, PDF e imágenes generadas en apps web sin errores de esquema (< 195 líneas).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';

abstract final class BrowserBlobDataDownloader {
  /// Tope defensivo de 32 MiB para evitar picos de RAM al cruzar el canal JS/Dart.
  static const int maxInlineBytes = 32 * 1024 * 1024;

  static const String _blobReadScript = '''
const res = await fetch(blobUrl);
const blob = await res.blob();
if (blob.size > maxBytes) {
  return { ok: false, reason: 'El archivo blob supera el límite seguro de 32 MB.' };
}
const dataUrl = await new Promise((resolve, reject) => {
  const reader = new FileReader();
  reader.onloadend = () => resolve(String(reader.result || ''));
  reader.onerror = () => reject(new Error('No se pudo leer el objeto blob.'));
  reader.readAsDataURL(blob);
});
const comma = dataUrl.indexOf(',');
return {
  ok: comma >= 0,
  base64: comma >= 0 ? dataUrl.slice(comma + 1) : '',
  mime: blob.type || 'application/octet-stream',
  size: blob.size
};
''';

  /// Garantiza y devuelve el directorio persistente `nano_downloads` de la aplicación.
  static Future<Directory> ensureDownloadsDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}nano_downloads');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Genera un nombre limpio, añade extensión según MIME si falta y evita sobrescribir archivos previos.
  static String uniqueSafeFilename(
    Directory directory,
    String? suggested, {
    String? mimeType,
  }) {
    var base = (suggested ?? '')
        .replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_')
        .trim();
    if (base.isEmpty || base == '.' || base == '..') base = 'descarga';
    if (base.runes.length > 60) {
      base = String.fromCharCodes(base.runes.take(60));
    }
    if (!base.contains('.')) {
      final ext = _extensionForMime(mimeType ?? '');
      if (ext != null) base = '$base.$ext';
    }
    var candidate = base;
    var counter = 1;
    while (File('${directory.path}${Platform.pathSeparator}$candidate').existsSync()) {
      final dot = base.lastIndexOf('.');
      candidate = dot > 0
          ? '${base.substring(0, dot)} ($counter)${base.substring(dot)}'
          : '$base ($counter)';
      counter++;
    }
    return candidate;
  }

  /// Guarda una URI `data:` en [directory] validando tamaño y decodificación.
  static Future<({File file, String mimeType})> saveDataUri({
    required Uri uri,
    required Directory directory,
    required String? suggestedFilename,
  }) async {
    final data = uri.data ?? UriData.parse(uri.toString());
    final mime = data.mimeType.isEmpty ? 'text/plain' : data.mimeType;
    final bytes = data.contentAsBytes();
    if (bytes.isEmpty) {
      throw const HttpException('El recurso data: está vacío.');
    }
    if (bytes.length > maxInlineBytes) {
      throw const HttpException('El recurso data: supera el límite seguro de 32 MB.');
    }
    final name = uniqueSafeFilename(directory, suggestedFilename, mimeType: mime);
    final file = File('${directory.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    return (file: file, mimeType: mime);
  }

  /// Extrae un `blob:` desde el origen activo del WebView y lo escribe en [directory].
  static Future<({File file, String mimeType})> saveBlobUri({
    required InAppWebViewController controller,
    required Uri blobUri,
    required Directory directory,
    required String? suggestedFilename,
    required bool Function() isAlive,
  }) async {
    final result = await controller.callAsyncJavaScript(
      functionBody: _blobReadScript,
      arguments: {'blobUrl': blobUri.toString(), 'maxBytes': maxInlineBytes},
    );
    if (!isAlive()) throw StateError('La pestaña se cerró.');
    final map = result?.value is Map
        ? Map<String, dynamic>.from(result!.value as Map)
        : null;
    if (map == null || map['ok'] != true) {
      throw HttpException(
        map?['reason']?.toString() ?? 'No se pudo extraer el archivo blob de la página.',
      );
    }
    final rawB64 = (map['base64'] ?? '').toString();
    final mime = (map['mime'] ?? 'application/octet-stream').toString();
    final bytes = rawB64.length > 262144
        ? await Isolate.run(() => base64Decode(rawB64))
        : base64Decode(rawB64);
    if (bytes.isEmpty) {
      throw const HttpException('El archivo blob descargado está vacío.');
    }
    final name = uniqueSafeFilename(directory, suggestedFilename, mimeType: mime);
    final file = File('${directory.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    return (file: file, mimeType: mime);
  }

  static String? _extensionForMime(String rawMime) {
    final clean = rawMime.split(';').first.trim().toLowerCase();
    return switch (clean) {
      'application/pdf' => 'pdf',
      'application/json' => 'json',
      'text/csv' => 'csv',
      'text/plain' => 'txt',
      'text/html' => 'html',
      'image/png' => 'png',
      'image/jpeg' => 'jpg',
      'image/webp' => 'webp',
      'image/svg+xml' => 'svg',
      'application/zip' => 'zip',
      _ => null,
    };
  }
}
