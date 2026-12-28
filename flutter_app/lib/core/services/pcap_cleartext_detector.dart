// pcap_cleartext_detector.dart — Detector defensivo de credenciales/tokens en texto plano en PCAP.
// QUÉ HACE: Inspecciona payloads TCP sin cifrar (HTTP, FTP, POP3/IMAP) en capturas propias
//   para alertar fugas de `Authorization: Basic/Bearer`, cookies HTTP o `USER`/`PASS` en claro.
// CÓMO FUNCIONA: Analiza los primeros 1024 bytes ASCII del payload y reporta únicamente
//   el tipo de fuga, protocolo y puerto — NUNCA imprime el valor real del secreto (OWASP LLM02).
// POR QUÉ EXISTE: Ayuda al dueño a detectar apps o servicios propios enviando claves sin TLS (< 75L).
library;

import 'dart:typed_data';

/// Detector de exposición de credenciales en texto claro sobre tráfico TCP sin TLS.
abstract final class PcapCleartextDetector {
  static final _httpBasic = RegExp(r'authorization:\s*basic\s+\S+', caseSensitive: false);
  static final _httpBearer = RegExp(r'authorization:\s*bearer\s+\S+', caseSensitive: false);
  static final _httpCookie = RegExp(r'^cookie:\s*\S+', caseSensitive: false, multiLine: true);
  static final _formPassword = RegExp(r'(?:^|&)(?:pass|password|passwd|pwd)=[^&\s]+', caseSensitive: false);
  static final _ftpPass = RegExp(r'^PASS\s+\S+', multiLine: true);

  /// Devuelve una alerta redactada (sin secretos) si [payload] contiene credenciales en claro.
  static String? inspectTcpPayload(Uint8List payload, int dstPort) {
    if (payload.length < 8) return null;
    // Ignorar tráfico TLS (ClientHello / Application Data 0x16/0x17).
    if (payload[0] == 0x16 || payload[0] == 0x17) return null;
    final sampleLen = payload.length < 1024 ? payload.length : 1024;
    final text = String.fromCharCodes(
      payload.sublist(0, sampleLen).map((b) => (b >= 9 && b <= 126) ? b : 32),
    );

    if (dstPort == 80 || dstPort == 8080 || dstPort == 8000) {
      if (_httpBasic.hasMatch(text)) {
        return 'HTTP/$dstPort: cabecera Authorization: Basic en texto claro [REDACTED]';
      }
      if (_httpBearer.hasMatch(text)) {
        return 'HTTP/$dstPort: token Authorization: Bearer sin TLS [REDACTED]';
      }
      if (_formPassword.hasMatch(text)) {
        return 'HTTP/$dstPort: parámetro de contraseña en formulario sin TLS [REDACTED]';
      }
      if (_httpCookie.hasMatch(text)) {
        return 'HTTP/$dstPort: cookie enviada por HTTP sin cifrar [REDACTED]';
      }
    } else if ((dstPort == 21 || dstPort == 110) && _ftpPass.hasMatch(text)) {
      final proto = dstPort == 21 ? 'FTP' : 'POP3';
      return '$proto/$dstPort: comando PASS en texto claro [REDACTED]';
    }
    return null;
  }
}
