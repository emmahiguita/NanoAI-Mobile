// browser_file_signature_sniffer.dart
//
// QUÉ HACE:
// Inspecciona la firma binaria (magic bytes), calcula SHA-256 en streaming y detecta
// discrepancias MIME o binarios ejecutables para Nano Download Guard en todas las plataformas.
//
// CÓMO FUNCIONA:
// - Lee los primeros 16 bytes del archivo en disco para identificar el MIME real sin cargarlo en RAM.
// - Detecta ejecutables Windows PE (`MZ`), Linux ELF, paquetes Android APK/ZIP, PDFs e imágenes.
// - Comprueba si un archivo ZIP contiene `AndroidManifest.xml` para clasificarlo como APK legítimo.
// - Evalúa nivel de riesgo (LOW, MEDIUM, HIGH, CRITICAL) ante discrepancias o protocolos inseguros.
//
// POR QUÉ EXISTE:
// Provee inspección de seguridad local 100% real en Windows, Linux, macOS y Android sin depender
// de canales nativos de terceros y manteniendo cada archivo estrictamente bajo 200 líneas.
library;

import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

abstract final class BrowserFileSignatureSniffer {
  static const String apkMime = 'application/vnd.android.package-archive';

  /// Calcula el hash SHA-256 leyendo el archivo en streaming.
  static Future<String> computeSha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  /// Identifica el tipo MIME real inspeccionando los magic bytes del encabezado binario.
  static Future<String> sniffRealMime(File file) async {
    final length = await file.length();
    if (length < 2) return 'application/octet-stream';

    final bytes = await file.openRead(0, 16).first;
    if (bytes.length < 2) return 'application/octet-stream';

    final b0 = bytes[0], b1 = bytes[1];
    final b2 = bytes.length > 2 ? bytes[2] : 0;
    final b3 = bytes.length > 3 ? bytes[3] : 0;

    // ZIP o APK (0x50 0x4B 0x03 0x04)
    if (b0 == 0x50 && b1 == 0x4B && b2 == 0x03 && b3 == 0x04) {
      final isApk = await _zipContainsManifest(file);
      return isApk ? apkMime : 'application/zip';
    }
    // PDF (%PDF-)
    if (b0 == 0x25 && b1 == 0x50 && b2 == 0x44 && b3 == 0x46) {
      return 'application/pdf';
    }
    // PNG (\x89PNG)
    if (b0 == 0x89 && b1 == 0x50 && b2 == 0x4E && b3 == 0x47) {
      return 'image/png';
    }
    // JPEG (\xFF\xD8\xFF)
    if (b0 == 0xFF && b1 == 0xD8 && b2 == 0xFF) {
      return 'image/jpeg';
    }
    // GIF (GIF8)
    if (b0 == 0x47 && b1 == 0x49 && b2 == 0x46 && b3 == 0x38) {
      return 'image/gif';
    }
    // RIFF / WebP (RIFF....WEBP)
    if (b0 == 0x52 && b1 == 0x49 && b2 == 0x46 && b3 == 0x46 && bytes.length >= 12) {
      final isWebp = bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50;
      if (isWebp) return 'image/webp';
    }
    // Linux ELF (\x7fELF)
    if (b0 == 0x7F && b1 == 0x45 && b2 == 0x4C && b3 == 0x46) {
      return 'application/x-executable';
    }
    // Windows PE Executable/DLL (MZ)
    if (b0 == 0x4D && b1 == 0x5A) {
      return 'application/x-dosexec';
    }

    return 'application/octet-stream';
  }

  /// Verifica si el encabezado ZIP contiene un archivo AndroidManifest.xml.
  static Future<bool> _zipContainsManifest(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes, verify: false);
      return archive.findFile('AndroidManifest.xml') != null;
    } catch (_) {
      return file.path.toLowerCase().endsWith('.apk');
    }
  }

  /// Comprueba si hay discrepancia sospechosa entre MIME declarado y detectado.
  static bool isMimeMismatch(String declared, String real, bool isApk) {
    if (declared.isEmpty || declared == 'application/octet-stream') return false;
    if (isApk && declared == 'application/zip') return false;
    return real != 'application/octet-stream' && declared != real;
  }

  /// Ejecuta la inspección completa y devuelve un mapa interoperable con el puente de compatibilidad.
  static Future<Map<String, dynamic>> inspectAsMap({
    required File file,
    required String declaredMime,
    required String sourceUrl,
  }) async {
    if (!await file.exists()) {
      return {'ok': false, 'error': 'Archivo no encontrado: ${file.path}'};
    }

    final sizeBytes = await file.length();
    final sha256 = await computeSha256(file);
    final realMime = await sniffRealMime(file);
    final normalizedDeclared = declaredMime.split(';').first.trim().toLowerCase();
    final isApk = realMime == apkMime || normalizedDeclared == apkMime || file.path.toLowerCase().endsWith('.apk');
    final mimeMismatch = isMimeMismatch(normalizedDeclared, realMime, isApk);

    final warnings = <String>[];
    var riskScore = 0;

    if (sourceUrl.toLowerCase().startsWith('http://')) {
      warnings.add('Descargado por HTTP sin cifrado TLS.');
      riskScore += 2;
    }
    if (mimeMismatch) {
      warnings.add('El tipo real ($realMime) no coincide con el declarado ($normalizedDeclared).');
      riskScore += 3;
    }
    if (realMime == 'application/x-dosexec' || realMime == 'application/x-executable') {
      warnings.add('Binario ejecutable nativo detectado ($realMime).');
      riskScore += 3;
    }
    if (isApk) {
      warnings.add('Paquete de aplicación Android (APK).');
      riskScore += 1;
    }

    final riskLevel = switch (riskScore) {
      >= 6 => 'CRITICAL',
      >= 4 => 'HIGH',
      >= 2 => 'MEDIUM',
      _ => 'LOW',
    };

    return {
      'ok': true,
      'filename': file.uri.pathSegments.lastOrNull ?? 'archivo',
      'path': file.path,
      'sizeBytes': sizeBytes,
      'sha256': sha256,
      'declaredMime': normalizedDeclared,
      'realMime': realMime,
      'mimeMismatch': mimeMismatch,
      'isApk': isApk,
      'sourceUrl': sourceUrl,
      'riskLevel': riskLevel,
      'warnings': warnings,
      'inspectedAtMs': DateTime.now().millisecondsSinceEpoch,
    };
  }
}
