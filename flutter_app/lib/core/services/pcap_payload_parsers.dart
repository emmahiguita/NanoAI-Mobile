// pcap_payload_parsers.dart — Extractores de payload para el analizador pcap.
// QUÉ HACE: Obtiene nombre DNS, Host HTTP y SNI TLS de un payload de transporte.
// CÓMO FUNCIONA: Parsers binarios acotados con comprobaciones de longitud.
// POR QUÉ EXISTE: Enriquece el análisis de pcaps sin dependencias externas (< 199L).
library;

import 'dart:convert';
import 'dart:typed_data';

/// Nombre de la primera pregunta DNS (UDP/53), o null si no aplica.
String? dnsQueryName(Uint8List p) {
  if (p.length < 13) return null;
  final questions = (p[4] << 8) | p[5];
  if (questions < 1) return null;
  var i = 12;
  final labels = <String>[];
  var guard = 0;
  while (i < p.length && guard++ < 128) {
    final len = p[i];
    if (len == 0) break;
    if (len > 63 || i + 1 + len > p.length) return null;
    labels.add(ascii.decode(p.sublist(i + 1, i + 1 + len), allowInvalid: true));
    i += 1 + len;
    if (labels.length > 32) return null;
  }
  return labels.isEmpty ? null : labels.join('.');
}

/// Host de la cabecera HTTP (TCP/80), o null si el payload no es una petición.
String? httpHost(Uint8List p) {
  if (p.length < 16) return null;
  final end = p.length > 2048 ? 2048 : p.length;
  final text = latin1.decode(p.sublist(0, end), allowInvalid: true);
  final first = text.split('\n').first.trim().toUpperCase();
  if (!(first.startsWith('GET ') ||
      first.startsWith('POST ') ||
      first.startsWith('HEAD ') ||
      first.startsWith('PUT '))) {
    return null;
  }
  final match = RegExp(r'\r?\nHost:\s*([^\r\n]+)', caseSensitive: false)
      .firstMatch(text);
  return match == null ? null : match[1]!.trim();
}

/// SNI del ClientHello TLS (TCP/443), o null si el payload no lo contiene.
String? tlsSni(Uint8List p) {
  if (p.length < 6 || p[0] != 0x16 || p[1] != 0x03) return null;
  var i = 5;
  if (i + 4 > p.length || p[i] != 0x01) return null;
  i += 4 + 2 + 32; // handshake header + version + random
  if (i >= p.length) return null;
  i += 1 + p[i]; // session id
  if (i + 2 > p.length) return null;
  i += 2 + ((p[i] << 8) | p[i + 1]); // cipher suites
  if (i >= p.length) return null;
  i += 1 + p[i]; // compression methods
  if (i + 2 > p.length) return null;
  final extensionsEnd = i + 2 + ((p[i] << 8) | p[i + 1]);
  i += 2;
  while (i + 4 <= extensionsEnd && i + 4 <= p.length) {
    final type = (p[i] << 8) | p[i + 1];
    final len = (p[i + 2] << 8) | p[i + 3];
    i += 4;
    if (i + len > p.length) return null;
    if (type == 0 && len >= 5) {
      var j = i + 2; // server_name_list length
      if (j + 3 > i + len) return null;
      j += 1; // name_type
      final nameLen = (p[j] << 8) | p[j + 1];
      j += 2;
      if (j + nameLen > i + len) return null;
      return utf8.decode(p.sublist(j, j + nameLen), allowMalformed: true);
    }
    i += len;
  }
  return null;
}
