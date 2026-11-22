import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

/// Nivel de riesgo evaluado por Nano Download Guard.
enum DownloadRiskLevel { low, medium, high, critical }

/// Informe detallado de un archivo descargado (incluyendo inspección nativa de APK).
class BrowserDownloadInspectionReport {
  final String filename;
  final String path;
  final int sizeBytes;
  final String sha256;
  final String declaredMime;
  final String realMime;
  final bool mimeMismatch;
  final bool isApk;
  final String sourceUrl;
  final DownloadRiskLevel riskLevel;
  final List<String> warnings;
  final String? apkPackageName;
  final String? apkVersionName;
  final List<String> apkDangerousPermissions;
  final List<String> apkCertSha256;

  const BrowserDownloadInspectionReport({
    required this.filename,
    required this.path,
    required this.sizeBytes,
    required this.sha256,
    required this.declaredMime,
    required this.realMime,
    required this.mimeMismatch,
    required this.isApk,
    required this.sourceUrl,
    required this.riskLevel,
    required this.warnings,
    this.apkPackageName,
    this.apkVersionName,
    this.apkDangerousPermissions = const [],
    this.apkCertSha256 = const [],
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String get shortSha256 =>
      sha256.length >= 16 ? '${sha256.substring(0, 16)}…' : sha256;
}

/// Orquesta la inspección local de archivos descargados (SHA-256, MIME real y APK).
///
/// QUÉ HACE:
/// - En Android delega en `NanoApkInspector.kt` (streaming SHA-256 + magic bytes + PackageManager).
/// - En otras plataformas o como respaldo calcula SHA-256 y tamaño localmente en Dart.
abstract final class BrowserDownloadGuard {
  static const _bridge = BrowserWebCompatibilityBridge();

  static Future<BrowserDownloadInspectionReport> inspect({
    required File file,
    required String declaredMime,
    required String sourceUrl,
  }) async {
    if (Platform.isAndroid) {
      final raw = await _bridge.inspectDownloadedFile(
        path: file.path,
        declaredMime: declaredMime,
        sourceUrl: sourceUrl,
      );
      if (raw['ok'] == true) {
        return _fromNativeMap(file.path, raw);
      }
    }
    return _fallbackInspect(
      file: file,
      declaredMime: declaredMime,
      sourceUrl: sourceUrl,
    );
  }

  static BrowserDownloadInspectionReport _fromNativeMap(
    String path,
    Map<String, dynamic> map,
  ) {
    final apk = map['apk'] is Map
        ? Map<String, dynamic>.from(map['apk'] as Map)
        : null;
    final warnings = (map['warnings'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final dangerous = (apk?['dangerousPermissions'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final certs = (apk?['certSha256'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    return BrowserDownloadInspectionReport(
      filename: map['filename']?.toString() ?? path.split(Platform.pathSeparator).last,
      path: path,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      sha256: map['sha256']?.toString() ?? '',
      declaredMime: map['declaredMime']?.toString() ?? '',
      realMime: map['realMime']?.toString() ?? 'application/octet-stream',
      mimeMismatch: map['mimeMismatch'] == true,
      isApk: map['isApk'] == true,
      sourceUrl: map['sourceUrl']?.toString() ?? '',
      riskLevel: _parseRisk(map['riskLevel']?.toString()),
      warnings: warnings,
      apkPackageName: apk?['packageName']?.toString(),
      apkVersionName: apk?['versionName']?.toString(),
      apkDangerousPermissions: dangerous,
      apkCertSha256: certs,
    );
  }

  static Future<BrowserDownloadInspectionReport> _fallbackInspect({
    required File file,
    required String declaredMime,
    required String sourceUrl,
  }) async {
    final digest = await sha256.bind(file.openRead()).first;
    final size = await file.length();
    final warnings = <String>[];
    if (sourceUrl.startsWith('http://')) {
      warnings.add('Descargado por HTTP sin cifrado TLS.');
    }
    final isApk = file.path.toLowerCase().endsWith('.apk');
    return BrowserDownloadInspectionReport(
      filename: file.uri.pathSegments.lastOrNull ?? 'archivo',
      path: file.path,
      sizeBytes: size,
      sha256: digest.toString(),
      declaredMime: declaredMime,
      realMime: declaredMime.isEmpty ? 'application/octet-stream' : declaredMime,
      mimeMismatch: false,
      isApk: isApk,
      sourceUrl: sourceUrl,
      riskLevel: warnings.isNotEmpty || isApk
          ? DownloadRiskLevel.medium
          : DownloadRiskLevel.low,
      warnings: warnings,
    );
  }

  static DownloadRiskLevel _parseRisk(String? raw) => switch (raw) {
        'CRITICAL' => DownloadRiskLevel.critical,
        'HIGH' => DownloadRiskLevel.high,
        'MEDIUM' => DownloadRiskLevel.medium,
        _ => DownloadRiskLevel.low,
      };
}
