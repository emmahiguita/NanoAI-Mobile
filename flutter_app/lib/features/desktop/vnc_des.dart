import 'dart:convert';
import 'dart:typed_data';

import 'vnc_des_tables.dart';

/// DES puro en Dart para VNC Authentication (RFB Security Type 2).
///
/// Implementación ECB estándar (FIPS 46-3). Solo se necesita cifrar
/// (challenge -> response), por lo que solo se expone [desEncryptBlock],
/// [reverseBits8], [vncAuthKey] y [vncAuthResponse].

int _permute(int input, List<int> table, int inputBits) {
  var output = 0;
  for (var i = 0; i < table.length; i++) {
    final srcBit = table[i] - 1;
    final bit = (input >> (inputBits - 1 - srcBit)) & 1;
    output = (output << 1) | bit;
  }
  return output;
}

int _rotl28(int v, int n) => ((v << n) | (v >> (28 - n))) & 0x0FFFFFFF;

/// Genera las 16 subclaves de ronda (48 bits cada una) desde una clave de 64 bits.
List<int> _generateSubkeys(int key) {
  final pc1 = _permute(key, desPc1, 64);
  var c = (pc1 >> 28) & 0x0FFFFFFF;
  var d = pc1 & 0x0FFFFFFF;
  final subkeys = List<int>.filled(16, 0);
  for (var i = 0; i < 16; i++) {
    c = _rotl28(c, desShifts[i]);
    d = _rotl28(d, desShifts[i]);
    subkeys[i] = _permute((c << 28) | d, desPc2, 56);
  }
  return subkeys;
}

/// Función de ronda f(R, K): expansión E -> XOR -> S-boxes -> P.
int _f(int r, int subkey) {
  final e = _permute(r, desE, 32);
  final x = e ^ subkey;
  var out = 0;
  for (var s = 0; s < 8; s++) {
    final bits = (x >> (42 - 6 * s)) & 0x3F;
    final row = ((bits >> 4) & 0x2) | (bits & 0x1);
    final col = (bits >> 1) & 0xF;
    out = (out << 4) | desSboxes[s][row * 16 + col];
  }
  return _permute(out, desP, 32);
}

/// Cifra un bloque de 64 bits (ECB, un solo bloque) con DES.
int _desBlock(int block, List<int> subkeys) {
  final ip = _permute(block, desIp, 64);
  var left = (ip >> 32) & 0xFFFFFFFF;
  var right = ip & 0xFFFFFFFF;
  for (var round = 0; round < 16; round++) {
    final f = _f(right, subkeys[round]);
    final newLeft = right;
    final newRight = left ^ f;
    left = newLeft;
    right = newRight;
  }
  final preOutput = (right << 32) | (left & 0xFFFFFFFF);
  return _permute(preOutput, desFp, 64);
}

/// Cifra un bloque de 8 bytes con DES (ECB). Devuelve los 8 bytes cifrados.
Uint8List desEncryptBlock(Uint8List block, Uint8List key) {
  assert(block.length == 8, 'DES opera sobre bloques de 8 bytes');
  assert(key.length == 8, 'La clave DES son 8 bytes');
  var blockInt = 0;
  for (var i = 0; i < 8; i++) {
    blockInt = (blockInt << 8) | block[i];
  }
  var keyInt = 0;
  for (var i = 0; i < 8; i++) {
    keyInt = (keyInt << 8) | key[i];
  }
  var encrypted = _desBlock(blockInt, _generateSubkeys(keyInt));
  final out = Uint8List(8);
  for (var i = 7; i >= 0; i--) {
    out[i] = encrypted & 0xFF;
    encrypted >>>= 8;
  }
  return out;
}

/// Invierte el orden de los 8 bits de un byte (requerido por VNC Auth).
int reverseBits8(int b) {
  var r = 0;
  for (var i = 0; i < 8; i++) {
    r = (r << 1) | ((b >> i) & 1);
  }
  return r;
}

/// Deriva la clave DES de 8 bytes desde [password] (RFC 6143 §7.1.2).
Uint8List vncAuthKey(String password) {
  final key = Uint8List(8);
  final bytes = utf8.encode(password);
  for (var i = 0; i < 8 && i < bytes.length; i++) {
    key[i] = reverseBits8(bytes[i] & 0xFF);
  }
  return key;
}

/// Responde al challenge de 16 bytes del servidor: 2 bloques DES/ECB.
Uint8List vncAuthResponse(Uint8List challenge16, Uint8List key) {
  assert(challenge16.length == 16, 'VNC Auth challenge son 16 bytes');
  final response = Uint8List(16);
  final b1 = Uint8List.fromList(challenge16.sublist(0, 8));
  final b2 = Uint8List.fromList(challenge16.sublist(8, 16));
  response.setAll(0, desEncryptBlock(b1, key));
  response.setAll(8, desEncryptBlock(b2, key));
  return response;
}
