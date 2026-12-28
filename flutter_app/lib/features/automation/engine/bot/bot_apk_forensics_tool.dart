// bot_apk_forensics_tool.dart — Inspector estático de APKs y forense rápido de archivos propios.
// QUÉ HACE: Calcula hashes reales (SHA-256/MD5), detecta tipo MIME real por magic bytes y, si el
//   archivo es un APK/ZIP, extrae permisos peligrosos, SDKs de rastreo, ABIs y estado de firma.
// CÓMO FUNCIONA: Opera 100% local en Dart puro usando `package:archive` y `package:crypto`,
//   extrayendo cadenas UTF-8 y UTF-16LE del binario `AndroidManifest.xml` sin requerir Java/root.
// POR QUÉ EXISTE: Aporta análisis estático de APKs y verificación forense instantánea (< 200L).
library;

import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'bot_apk_security_checks.dart';

/// Herramienta defensiva de análisis estático de APKs e integridad forense de archivos.
abstract final class BotApkForensicsTool {
  static const _dangerousPermissions = [
    'BIND_ACCESSIBILITY_SERVICE',
    'SYSTEM_ALERT_WINDOW',
    'REQUEST_INSTALL_PACKAGES',
    'READ_SMS',
    'RECEIVE_SMS',
    'SEND_SMS',
    'READ_CONTACTS',
    'RECORD_AUDIO',
    'ACCESS_FINE_LOCATION',
    'CAMERA',
    'READ_CALL_LOG',
    'WRITE_EXTERNAL_STORAGE',
    'QUERY_ALL_PACKAGES',
  ];

  static const _trackerMarkers = {
    'Firebase Analytics': 'firebase.analytics',
    'Meta / Facebook SDK': 'facebook.appevents',
    'AppsFlyer': 'appsflyer',
    'Adjust': 'adjust.sdk',
    'Branch.io': 'branch.io',
    'Google Ads / DoubleClick': 'doubleclick',
  };

  /// Ejecuta inspección forense de cualquier archivo local y análisis profundo si es APK/ZIP.
  static Future<String> inspectPath(String rawPath) async {
    final path = rawPath.trim().replaceAll('"', '');
    if (path.isEmpty) {
      return 'Indica una ruta real. Ej: apk: /sdcard/Download/app.apk o forense: /ruta/archivo';
    }
    final file = File(path);
    if (!await file.exists()) {
      return '[forense] Archivo no encontrado o sin permiso de lectura: $path';
    }

    final stat = await file.stat();
    if (stat.size > 120 * 1024 * 1024) {
      return '[forense] Archivo demasiado grande (${(stat.size / (1024 * 1024)).toStringAsFixed(1)} MB; límite 120 MB).';
    }

    final bytes = await file.readAsBytes();
    final sha256Hex = sha256.convert(bytes).toString();
    final md5Hex = md5.convert(bytes).toString();
    final mime = _detectMagicMime(bytes);
    final sizeKb = (bytes.length / 1024).toStringAsFixed(1);

    final buf = StringBuffer()
      ..writeln('FORENSE DE ARCHIVO · ${file.uri.pathSegments.last}')
      ..writeln('Ruta: $path')
      ..writeln('Tamaño: $sizeKb KB · Tipo real (magic bytes): $mime')
      ..writeln('SHA-256: $sha256Hex')
      ..writeln('MD5: $md5Hex');

    if (mime.startsWith('ZIP/APK')) {
      _appendApkAnalysis(buf, bytes);
    }
    return buf.toString().trim();
  }

  /// Extrae estructura interna, firmas, ABIs, permisos peligrosos y trackers de un APK.
  /// Incluye guardia anti-Zip-Bomb (máximo 10,000 entradas, 500 MB descomprimidos y 8 MB manifest).
  static void _appendApkAnalysis(StringBuffer buf, List<int> bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      if (archive.length > 10000) {
        buf.writeln('[WARN] Posible Zip Bomb detectado (${archive.length} entradas > límite 10,000). Análisis detenido.');
        return;
      }
      var totalUncompressed = 0;
      for (final entry in archive) {
        totalUncompressed += entry.size;
        if (totalUncompressed > 500 * 1024 * 1024) {
          buf.writeln('[WARN] Posible Zip Bomb detectado (> 500 MB descomprimidos). Análisis detenido.');
          return;
        }
      }
      final abis = <String>{};
      final signatures = <String>[];
      var dexCount = 0;
      ArchiveFile? manifest;

      for (final entry in archive) {
        final name = entry.name;
        if (name == 'AndroidManifest.xml') manifest = entry;
        if (RegExp(r'^classes\d*\.dex$').hasMatch(name)) dexCount++;
        if (name.startsWith('lib/') && name.split('/').length >= 3) {
          abis.add(name.split('/')[1]);
        }
        if (name.startsWith('META-INF/') &&
            (name.endsWith('.RSA') || name.endsWith('.DSA') || name.endsWith('.EC'))) {
          signatures.add(name);
        }
      }

      buf
        ..writeln('\n=== ANÁLISIS ESTÁTICO APK ===')
        ..writeln('Entradas ZIP: ${archive.length} · DEX: $dexCount · ABIs: ${abis.isEmpty ? 'ninguna (solo Dalvik/Dart)' : abis.join(', ')}')
        ..writeln('Firma v1 (META-INF): ${signatures.isEmpty ? '[WARN] Sin certificado v1 (puede usar solo v2/v3 o no estar firmado)' : signatures.join(', ')}');

      if (manifest == null) {
        buf.writeln('Nota: Es un ZIP estándar (no contiene AndroidManifest.xml).');
        return;
      }
      if (manifest.size > 8 * 1024 * 1024) {
        buf.writeln('[WARN] AndroidManifest.xml excede 8 MB; omitido por seguridad.');
        return;
      }

      final rawManifest = manifest.content as List<int>;
      final corpus = _extractReadableStrings(rawManifest);
      final foundPerms = _dangerousPermissions.where(corpus.contains).toList();
      final foundTrackers = _trackerMarkers.entries
          .where((e) => corpus.toLowerCase().contains(e.value))
          .map((e) => e.key)
          .toList();

      final risk = foundPerms.length >= 4
          ? 'ALTO (${foundPerms.length} permisos sensibles)'
          : foundPerms.isNotEmpty
              ? 'MEDIO (${foundPerms.length} permisos sensibles)'
              : 'BAJO (sin permisos críticos detectados)';

      buf
        ..writeln('Riesgo de permisos: $risk')
        ..writeln(
          foundPerms.isEmpty
              ? 'Permisos peligrosos: Ninguno detectado'
              : 'Permisos peligrosos:\n${foundPerms.map((p) => '  - [WARN] android.permission.$p').join('\n')}',
        )
        ..writeln(
          'Trackers detectados: ${foundTrackers.isEmpty ? 'Ninguno en manifiesto' : foundTrackers.join(', ')}',
        );
      BotApkSecurityChecks.append(
        buf, bytes: bytes, archive: archive, manifestCorpus: corpus,
      );
    } catch (e) {
      buf.writeln('[WARN] No se pudo decodificar el archivo ZIP/APK: $e');
    }
  }

  /// Extrae cadenas ASCII y UTF-16LE (formato nativo del pool AXML de AndroidManifest.xml).
  static String _extractReadableStrings(List<int> bytes) {
    final ascii = String.fromCharCodes(bytes.where((b) => b >= 32 && b <= 126));
    final utf16Chars = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      if (bytes[i + 1] == 0 && bytes[i] >= 32 && bytes[i] <= 126) {
        utf16Chars.add(bytes[i]);
      }
    }
    return '$ascii\n${String.fromCharCodes(utf16Chars)}';
  }

  /// Identifica el tipo real de archivo por cabecera binaria (evita extensiones falsas).
  static String _detectMagicMime(List<int> b) {
    if (b.length >= 4 && b[0] == 0x50 && b[1] == 0x4B && b[2] == 0x03 && b[3] == 0x04) {
      return 'ZIP/APK (application/vnd.android.package-archive)';
    }
    if (b.length >= 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46) {
      return 'PDF (application/pdf)';
    }
    if (b.length >= 4 && b[0] == 0x7F && b[1] == 0x45 && b[2] == 0x4C && b[3] == 0x46) {
      return 'ELF Binary (application/x-executable)';
    }
    if (b.length >= 4 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return 'PNG (image/png)';
    }
    if (b.length >= 15 && utf8.decode(b.sublist(0, 15), allowMalformed: true) == 'SQLite format 3') {
      return 'SQLite 3 Database';
    }
    return 'Binario / Texto plano';
  }
}
