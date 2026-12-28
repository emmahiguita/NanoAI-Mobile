// browser_url_sanitizer.dart — Limpiador unificado de parámetros de rastreo al copiar o compartir.
//
// QUÉ HACE:
// Reutiliza [BrowserPrivacyShieldRules.stripTrackingParameters] para eliminar parámetros
// publicitarios y de seguimiento (`utm_*`, `fbclid`, `gclid`, `si`, `igsh`, `gbraid`, `wbraid`,
// `ref_src`, `spm`, `pp`, `feature=shared`) con una sola fuente de verdad.
//
// CÓMO FUNCIONA:
// Parsea la URI de forma segura y delega al motor compartido del Escudo sin duplicar listas.
//
// POR QUÉ EXISTE:
// Mantiene paridad exacta entre la navegación y los enlaces compartidos (< 45 líneas, DRY).
library;

import 'browser_privacy_shield_rules.dart';

/// Utilidad pura para limpiar rastreadores de URLs antes de copiar o compartir.
abstract final class BrowserUrlSanitizer {
  /// Devuelve la URL sin parámetros de rastreo; si la entrada no es válida, la devuelve intacta.
  static String clean(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasQuery) return trimmed;
    final cleaned = BrowserPrivacyShieldRules.stripTrackingParameters(uri);
    return cleaned == uri ? trimmed : cleaned.toString();
  }
}
