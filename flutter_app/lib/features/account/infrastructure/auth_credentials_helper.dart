import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Funciones auxiliares para derivación segura de contraseñas (PBKDF2-HMAC-SHA256) y UIDs.
class AuthCredentialsHelper {
  const AuthCredentialsHelper._();

  static const int _pbkdf2Iterations = 10000;
  static const int _saltBytes = 16;
  static const int _dkLen = 32;
  static const String _pbkdf2Prefix = 'pbkdf2_v1';

  /// Deriva un hash con salt aleatorio por usuario usando PBKDF2-HMAC-SHA256.
  static String hashPassword(String password) {
    final rnd = Random.secure();
    final salt = List<int>.generate(_saltBytes, (_) => rnd.nextInt(256));
    final dk = _pbkdf2HmacSha256(utf8.encode(password), salt, _pbkdf2Iterations, _dkLen);
    return '$_pbkdf2Prefix\$${base64Url.encode(salt)}\$${base64Url.encode(dk)}';
  }

  /// Verifica una contraseña contra un hash PBKDF2 o SHA-256 heredado en tiempo constante.
  static bool verifyPassword(String password, String storedHash) {
    if (storedHash.startsWith('$_pbkdf2Prefix\$')) {
      final parts = storedHash.split('\$');
      if (parts.length != 3) return false;
      try {
        final salt = base64Url.decode(parts[1]);
        final expected = base64Url.decode(parts[2]);
        final actual = _pbkdf2HmacSha256(
          utf8.encode(password),
          salt,
          _pbkdf2Iterations,
          expected.length,
        );
        return _constantTimeEquals(actual, expected);
      } catch (_) {
        return false;
      }
    }
    final legacy = utf8.encode(sha256.convert(utf8.encode(password)).toString());
    return _constantTimeEquals(legacy, utf8.encode(storedHash));
  }

  static bool isLegacyHash(String storedHash) => !storedHash.startsWith('$_pbkdf2Prefix\$');

  static List<int> _pbkdf2HmacSha256(
    List<int> password,
    List<int> salt,
    int iterations,
    int keyLength,
  ) {
    final hmac = Hmac(sha256, password);
    final result = BytesBuilder(copy: false);
    var blockIndex = 1;
    while (result.length < keyLength) {
      final blockInput = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (blockIndex >> 24) & 0xff
        ..[salt.length + 1] = (blockIndex >> 16) & 0xff
        ..[salt.length + 2] = (blockIndex >> 8) & 0xff
        ..[salt.length + 3] = blockIndex & 0xff;
      var u = hmac.convert(blockInput).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      result.add(t);
      blockIndex++;
    }
    return result.toBytes().sublist(0, keyLength);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String deriveUserUid(String email) {
    final hash = sha256.convert(utf8.encode(email.trim().toLowerCase())).toString();
    return 'usr_${hash.substring(0, 24)}';
  }

  static String deriveGoogleUid(String email) {
    final hash = sha256.convert(utf8.encode(email.trim().toLowerCase())).toString();
    return 'goog_${hash.substring(0, 20)}';
  }

  static bool isValidEmail(String email) {
    final clean = email.trim().toLowerCase();
    return clean.contains('@') && clean.contains('.');
  }
}
