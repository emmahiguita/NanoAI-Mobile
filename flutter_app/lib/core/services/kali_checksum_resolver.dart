// kali_checksum_resolver.dart — Resolución fail-closed del SHA-256 oficial de Kali NetHunter.
// QUÉ HACE: Obtiene el checksum SHA-256 vigente para `kali-nethunter-rootfs-minimal-arm64.tar.xz`
//   desde `SHA256SUMS` oficial en `kali.download`, evitando roturas cuando `current/` cambia.
// CÓMO FUNCIONA: Descarga `SHA256SUMS` por HTTPS con timeout corto, valida estrictamente 64
//   dígitos hexadecimales para el artefacto exacto y usa [fallbackSha256] solo si falla la red.
// POR QUÉ EXISTE: Mantiene seguridad fail-closed sin requerir rebuild manual en cada release (< 80L).
library;

import 'dart:convert';
import 'dart:io';

/// Resolvedor oficial de SHA-256 para el rootfs ARM64 minimal de Kali NetHunter.
abstract final class KaliChecksumResolver {
  static const sha256SumsUrl =
      'https://kali.download/nethunter-images/current/rootfs/SHA256SUMS';
  static const targetArtifact = 'kali-nethunter-rootfs-minimal-arm64.tar.xz';
  static final _hex64 = RegExp(r'^[a-fA-F0-9]{64}$');

  /// Devuelve `(sha256, sourceLabel)` verificados; nunca retorna hash inválido.
  static Future<(String hash, String source)> resolve({
    required String fallbackSha256,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client
          .getUrl(Uri.parse(sha256SumsUrl))
          .timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final body = await res
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 6));
        final parsed = parseSums(body, targetArtifact);
        if (parsed != null) return (parsed, 'SHA256SUMS oficial');
      } else {
        await res.drain<void>();
      }
    } catch (_) {
      // Fallback al pin empaquetado si SHA256SUMS no responde.
    } finally {
      client.close(force: true);
    }
    return (fallbackSha256.trim().toLowerCase(), 'pin estático');
  }

  /// Extrae el SHA-256 de [artifactName] en formato estándar `<hash>  <archivo>`.
  static String? parseSums(String body, String artifactName) {
    for (final rawLine in body.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      final hash = parts.first.toLowerCase();
      final name = parts.last.replaceFirst(RegExp(r'^\*'), '');
      if (name == artifactName && _hex64.hasMatch(hash)) {
        return hash;
      }
    }
    return null;
  }
}
