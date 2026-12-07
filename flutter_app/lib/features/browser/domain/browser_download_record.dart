// browser_download_record.dart — Modelo inmutable de registro de descarga verificada.
//
// QUÉ HACE:
// Representa el estado, progreso, tamaño formateado, hash SHA-256 y nivel de riesgo de cada
// archivo gestionado por [BrowserDownloadsNotifier].
//
// CÓMO FUNCIONA:
// Calcula fracción de progreso, existencia física en disco y copias inmutables (`copyWith`).
//
// POR QUÉ EXISTE:
// Separa el modelo de dominio del notificador y almacenamiento JSON (< 115 líneas, SRP).
library;

import 'dart:io';

import '../infrastructure/browser_download_guard.dart';

enum BrowserDownloadStatus { downloading, completed, failed }

class BrowserDownloadRecord {
  final String id;
  final String filename;
  final String savedPath;
  final String sourceUrl;
  final String mimeType;
  final int sizeBytes;
  final int receivedBytes;
  final String sha256;
  final DownloadRiskLevel riskLevel;
  final BrowserDownloadStatus status;
  final DateTime createdAt;
  final String? errorMessage;

  const BrowserDownloadRecord({
    required this.id,
    required this.filename,
    required this.savedPath,
    required this.sourceUrl,
    required this.mimeType,
    required this.sizeBytes,
    required this.receivedBytes,
    required this.sha256,
    required this.riskLevel,
    required this.status,
    required this.createdAt,
    this.errorMessage,
  });

  double? get progressFraction =>
      (status == BrowserDownloadStatus.downloading && sizeBytes > 0)
          ? (receivedBytes / sizeBytes).clamp(0.0, 1.0)
          : null;

  bool get existsOnDisk => savedPath.isNotEmpty && File(savedPath).existsSync();

  String get formattedSize {
    final bytes = sizeBytes > 0 ? sizeBytes : receivedBytes;
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String get shortSha256 =>
      sha256.length >= 12 ? '${sha256.substring(0, 12)}…' : sha256;

  BrowserDownloadRecord copyWith({
    String? filename,
    String? savedPath,
    String? mimeType,
    int? sizeBytes,
    int? receivedBytes,
    String? sha256,
    DownloadRiskLevel? riskLevel,
    BrowserDownloadStatus? status,
    String? errorMessage,
  }) => BrowserDownloadRecord(
    id: id,
    filename: filename ?? this.filename,
    savedPath: savedPath ?? this.savedPath,
    sourceUrl: sourceUrl,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    receivedBytes: receivedBytes ?? this.receivedBytes,
    sha256: sha256 ?? this.sha256,
    riskLevel: riskLevel ?? this.riskLevel,
    status: status ?? this.status,
    createdAt: createdAt,
    errorMessage: errorMessage ?? this.errorMessage,
  );
}
