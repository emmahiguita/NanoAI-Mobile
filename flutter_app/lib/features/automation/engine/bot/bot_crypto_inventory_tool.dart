// bot_crypto_inventory_tool.dart — Inventario criptográfico y preparación post-cuántica (PQC).
// QUÉ HACE: Escanea una carpeta de código/configuración propia (vía SAF) para clasificar
//   algoritmos criptográficos en Obsoletos, Clásicos (plan de transición PQC) y Modernos/PQC.
// CÓMO FUNCIONA: Analiza archivos de texto/código hasta 150 archivos (512 KB c/u) con patrones
//   deterministas y emite un reporte estructurado por capa sin subir código a Internet.
// POR QUÉ EXISTE: Aplica la recomendación NIST IR 8547 de inventario criptográfico local (< 150L).
library;

import 'dart:io';

/// Escáner defensivo de inventario criptográfico y riesgo post-cuántico en repositorios propios.
abstract final class BotCryptoInventoryTool {
  static const _exts = {
    '.dart', '.kt', '.java', '.rs', '.go', '.py', '.js', '.ts', '.c', '.cpp', '.h',
    '.yaml', '.yml', '.json', '.toml', '.conf', '.xml', '.properties', '.sh',
  };

  static final Map<String, RegExp> _obsolete = {
    'MD5 (roto para colisiones)': RegExp(r'\bmd5\b', caseSensitive: false),
    'SHA-1 (obsoleto)': RegExp(r'\bsha-?1\b', caseSensitive: false),
    'DES / 3DES (débil)': RegExp(r'\b(?:3?des|desede)\b', caseSensitive: false),
    'RC4 (roto)': RegExp(r'\brc4\b', caseSensitive: false),
    'Modo AES-ECB (inseguro)': RegExp(r'aes[/_\-\s]?(?:128|192|256)?[/_\-\s]?ecb', caseSensitive: false),
    'TLS 1.0 / 1.1 (legado)': RegExp(r'\btls\s?v?1\.[01]\b', caseSensitive: false),
  };

  static final Map<String, RegExp> _quantumTransition = {
    'RSA (clásico · plan PQC)': RegExp(r'\brsa(?:2048|3072|4096|\b)', caseSensitive: false),
    'ECDSA / ECC (clásico · plan PQC)': RegExp(r'\b(?:ecdsa|secp256|p-256|p-384)\b', caseSensitive: false),
    'ECDH / DH (clásico · plan PQC)': RegExp(r'\b(?:ecdh|x25519|diffie-hellman)\b', caseSensitive: false),
  };

  static final Map<String, RegExp> _modernAndPqc = {
    'AES-GCM (simétrico moderno)': RegExp(r'aes[/_\-\s]?(?:128|256)?[/_\-\s]?gcm', caseSensitive: false),
    'ChaCha20-Poly1305 (moderno)': RegExp(r'chacha20', caseSensitive: false),
    'Argon2 / scrypt (KDF moderno)': RegExp(r'\b(?:argon2i?d?|scrypt)\b', caseSensitive: false),
    'ML-KEM / Kyber (Post-Cuántico)': RegExp(r'\b(?:ml-?kem|kyber)\b', caseSensitive: false),
    'ML-DSA / Dilithium (Post-Cuántico)': RegExp(r'\b(?:ml-?dsa|dilithium)\b', caseSensitive: false),
    'SLH-DSA / SPHINCS+ (Post-Cuántico)': RegExp(r'\b(?:slh-?dsa|sphincs)\b', caseSensitive: false),
  };

  /// Escanea un archivo o carpeta local y genera el inventario criptográfico por categoría.
  static Future<String> scanPath(String rawPath) async {
    final path = rawPath.trim().replaceAll('"', '');
    if (path.isEmpty) return 'Indica una carpeta o archivo propio. Ej: crypto: /ruta/proyecto';
    final type = await FileSystemEntity.type(path);
    if (type == FileSystemEntityType.notFound) {
      return '[crypto] Ruta no encontrada o sin permiso: $path';
    }

    final files = <File>[];
    if (type == FileSystemEntityType.file) {
      files.add(File(path));
    } else if (type == FileSystemEntityType.directory) {
      await for (final entity in Directory(path).list(recursive: true, followLinks: false)) {
        if (files.length >= 150) break;
        if (entity is! File) continue;
        final lower = entity.path.toLowerCase();
        if (lower.contains('/.git/') || lower.contains('/build/') || lower.contains('/node_modules/')) {
          continue;
        }
        if (_exts.any(lower.endsWith)) files.add(entity);
      }
    }

    final foundObsolete = <String, int>{};
    final foundQuantum = <String, int>{};
    final foundModern = <String, int>{};
    var scanned = 0;

    for (final file in files) {
      try {
        if (await file.length() > 512 * 1024) continue;
        final text = await file.readAsString();
        scanned++;
        _tally(_obsolete, text, foundObsolete);
        _tally(_quantumTransition, text, foundQuantum);
        _tally(_modernAndPqc, text, foundModern);
      } catch (_) {}
    }

    final buf = StringBuffer()
      ..writeln('INVENTARIO CRIPTOGRÁFICO & POST-CUÁNTICO (NIST IR 8547)')
      ..writeln('Ruta: $path · Archivos analizados: $scanned');

    if (foundObsolete.isEmpty && foundQuantum.isEmpty && foundModern.isEmpty) {
      buf.writeln('No se detectaron referencias criptográficas explícitas.');
      return buf.toString().trim();
    }

    if (foundObsolete.isNotEmpty) {
      buf.writeln('\n[HIGH] Algoritmos obsoletos (migrar de inmediato):');
      foundObsolete.forEach((k, v) => buf.writeln('  - [WARN] $k ($v archivo(s))'));
    }
    if (foundQuantum.isNotEmpty) {
      buf.writeln('\n[INFO] Clásicos con transición PQC recomendada (2030–2035):');
      foundQuantum.forEach((k, v) => buf.writeln('  - $k ($v archivo(s))'));
    }
    if (foundModern.isNotEmpty) {
      buf.writeln('\n[OK] Primitivas modernas / Post-Cuánticas detectadas:');
      foundModern.forEach((k, v) => buf.writeln('  - $k ($v archivo(s))'));
    }
    return buf.toString().trim();
  }

  static void _tally(Map<String, RegExp> rules, String text, Map<String, int> acc) {
    for (final entry in rules.entries) {
      if (entry.value.hasMatch(text)) {
        acc[entry.key] = (acc[entry.key] ?? 0) + 1;
      }
    }
  }
}
