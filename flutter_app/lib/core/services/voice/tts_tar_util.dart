// tts_tar_util.dart — Extracción compartida de tar.bz2 para modelos TTS.
//
// QUÉ HACE: descomprime y extrae un `tar.bz2` de modelos TTS a un directorio plano,
// preservando subrutas (espeak-ng-data) o aplanando, según [flat].
// CÓMO FUNCIONA: decode BZip2 + Tar en memoria sobre el archivo completo; se ejecuta
// dentro de `Isolate.run` para no bloquear la UI. POR QUÉ: mismo patrón para los
// stores de VITS, Piper y Supertonic sin duplicar lógica (< 60 líneas).
library;

import 'dart:io';

import 'package:archive/archive.dart';

/// Extrae [archivePath] en [dirPath]. Con [flat] los archivos van directos a la raíz
/// (usando su nombre base); si no, se conserva la estructura relativa de subcarpetas.
/// Devuelve `true` si se escribieron al menos [minFiles] archivos.
bool extractTarBz2ToDirSync(
  String archivePath,
  String dirPath, {
  bool flat = false,
  int minFiles = 1,
}) {
  final bz2Bytes = File(archivePath).readAsBytesSync();
  final tarBytes = BZip2Decoder().decodeBytes(bz2Bytes);
  final archive = TarDecoder().decodeBytes(tarBytes);

  var wrote = 0;
  final targetDir = Directory(dirPath);
  if (!targetDir.existsSync()) targetDir.createSync(recursive: true);

  for (final entry in archive) {
    if (!entry.isFile || entry.name.isEmpty) continue;
    final segments = entry.name.split('/')..removeWhere((s) => s.isEmpty);
    if (segments.isEmpty) continue;
    final fileName = segments.removeLast();
    if (fileName.isEmpty) continue;
    // La carpeta raíz del tar (primer segmento) no se recrea: es el nombre del modelo.
    if (segments.isNotEmpty) segments.removeAt(0);

    String outPath;
    if (flat || segments.isEmpty) {
      outPath = '$dirPath${Platform.pathSeparator}$fileName';
    } else {
      final sub = segments.join(Platform.pathSeparator);
      outPath = '$dirPath${Platform.pathSeparator}$sub${Platform.pathSeparator}$fileName';
    }
    final outFile = File(outPath);
    outFile.parent.createSync(recursive: true);
    outFile.writeAsBytesSync(entry.content as List<int>, flush: true);
    wrote++;
  }
  return wrote >= minFiles;
}
