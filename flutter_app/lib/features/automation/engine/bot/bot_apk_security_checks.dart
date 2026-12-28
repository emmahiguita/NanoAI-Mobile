// bot_apk_security_checks.dart — Checks defensivos MobSF de firma v2/v3, network_security_config y flags.
//
// QUÉ HACE:
// Complementa [BotApkForensicsTool] verificando el bloque binario `APK Sig Block 42` (firma v2/v3),
// la presencia de `network_security_config` y flags defensivos del manifiesto (`debuggable`,
// `usesCleartextTraffic`, `allowBackup`) sin root ni librerías externas.
//
// CÓMO FUNCIONA:
// Busca la firma mágica de 16 bytes `APK Sig Block 42` en los bytes del APK y analiza entradas XML
// y cadenas decodificadas del pool AXML de `AndroidManifest.xml`.
//
// POR QUÉ EXISTE:
// Mantiene `bot_apk_forensics_tool.dart` < 195 líneas separando reglas MobSF por SRP (< 70L).
library;

import 'dart:convert';
import 'package:archive/archive.dart';

/// Comprobaciones estáticas adicionales inspiradas en MobSF (`cert_analysis` / `network_security`).
abstract final class BotApkSecurityChecks {
  static final List<int> _sigBlockMagic = ascii.encode('APK Sig Block 42');

  /// Añade al reporte APK la firma v2/v3, configuración de red y flags de endurecimiento.
  static void append(
    StringBuffer buf, {
    required List<int> bytes,
    required Archive archive,
    required String manifestCorpus,
  }) {
    final hasV2V3 = _containsBytes(bytes, _sigBlockMagic);
    final hasNetCfg = archive.any(
      (e) => e.name.toLowerCase().contains('network_security_config'),
    );
    final low = manifestCorpus.toLowerCase();
    final flags = <String>[
      if (low.contains('usescleartexttraffic')) 'usesCleartextTraffic declarado',
      if (low.contains('debuggable')) 'atributo debuggable presente en AXML',
      if (low.contains('allowbackup')) 'atributo allowBackup presente en AXML',
      if (low.contains('networksecurityconfig')) 'networkSecurityConfig referenciado',
    ];

    buf
      ..writeln(
        'Firma APK v2/v3 (Sig Block 42): ${hasV2V3 ? '[OK] Presente' : '[WARN] No detectada (solo v1 o sin firmar)'}',
      )
      ..writeln(
        'Network Security Config: ${hasNetCfg ? '[OK] Archivo XML incluido' : '[INFO] No se encontró XML explícito'}',
      )
      ..writeln(
        'Flags de manifiesto: ${flags.isEmpty ? 'Sin flags sensibles declarados' : flags.join(' · ')}',
      );
  }

  static bool _containsBytes(List<int> haystack, List<int> needle) {
    if (needle.isEmpty || haystack.length < needle.length) return false;
    final limit = haystack.length - needle.length;
    for (var i = 0; i <= limit; i++) {
      var match = true;
      for (var j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return true;
    }
    return false;
  }
}
