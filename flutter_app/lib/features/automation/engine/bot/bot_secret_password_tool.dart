// bot_secret_password_tool.dart — Escáner defensivo de secretos, evaluador y generador de claves.
// QUÉ HACE: Escanea archivos/carpetas propias buscando API keys/tokens expuestos (enmascarados),
//   evalúa la entropía real de contraseñas sin guardarlas y genera claves seguras con CSPRNG.
// CÓMO FUNCIONA: Usa `Random.secure()`, cálculo real de entropía de Shannon y expresiones regulares
//   estándar de proveedores (AWS, Google/Firebase, GitHub, OpenAI, Stripe, claves PEM y JWT).
// POR QUÉ EXISTE: Previene fugas de credenciales propias y claves débiles 100% offline (< 200L).
library;

import 'dart:convert';
import 'dart:math';

import 'bot_secret_scanner.dart';

/// Utilidades defensivas de higiene de secretos y contraseñas (100% local, cero red).
abstract final class BotSecretPasswordTool {
  static const _wordPool = [
    'bruma', 'cedro', 'pulso', 'coral', 'nube', 'farol', 'piedra', 'lince',
    'viento', 'trazo', 'silva', 'monte', 'roble', 'delta', 'astro', 'cauce',
    'faro', 'sierra', 'pluma', 'taller', 'cumbre', 'balsa', 'verso', 'llave',
  ];

  /// Presenta en Studio la cobertura y las ubicaciones del escáner compartido.
  static Future<String> scanPath(String rawPath) async =>
      (await BotSecretScanner.scan(rawPath.trim())).describe();

  /// Evalúa la resistencia real de una contraseña (entropía + patrones) sin exponerla.
  static String auditPasswordStrength(String pwd) {
    if (pwd.isEmpty) return 'Uso: clave: <contraseña_de_prueba_a_evaluar>';
    final hasLower = RegExp(r'[a-z]').hasMatch(pwd);
    final hasUpper = RegExp(r'[A-Z]').hasMatch(pwd);
    final hasDigit = RegExp(r'[0-9]').hasMatch(pwd);
    final hasSym = RegExp(r'[^a-zA-Z0-9]').hasMatch(pwd);
    final pool = (hasLower ? 26 : 0) + (hasUpper ? 26 : 0) + (hasDigit ? 10 : 0) + (hasSym ? 32 : 0);
    final entropyBits = pool > 0 ? pwd.length * (log(pool) / ln2) : 0.0;

    final warnings = <String>[];
    if (pwd.length < 12) warnings.add('[WARN] Longitud corta (${pwd.length} caracteres; mínimo recomendado: 14).');
    if (RegExp(r'(1234|abcd|qwerty|password|admin|0000)', caseSensitive: false).hasMatch(pwd)) {
      warnings.add('[HIGH] Contiene secuencia o palabra común fácilmente adivinable.');
    }
    if (RegExp(r'(.)\1\1').hasMatch(pwd)) {
      warnings.add('[WARN] Contiene 3+ caracteres repetidos seguidos.');
    }
    if (!hasUpper || !hasDigit || !hasSym) {
      warnings.add('[INFO] Combina mayúsculas, minúsculas, números y símbolos para mayor entropía.');
    }

    final effectiveBits = (entropyBits - (warnings.length * 10)).clamp(0, 140);
    final level = effectiveBits >= 80
        ? '4/4 · MUY FUERTE'
        : effectiveBits >= 60
            ? '3/4 · FUERTE'
            : effectiveBits >= 42
                ? '2/4 · MEDIA'
                : effectiveBits >= 28
                    ? '1/4 · DÉBIL'
                    : '0/4 · MUY DÉBIL';

    return 'AUDITORÍA DE CONTRASEÑA (offline, sin guardar texto plano)\n'
        'Longitud: ${pwd.length} · Entropía estimada: ${effectiveBits.toStringAsFixed(1)} bits\n'
        'Nivel: $level\n'
        '${warnings.isEmpty ? 'Sin debilidades estructurales detectadas.' : warnings.join('\n')}';
  }

  /// Genera credenciales criptográficamente aleatorias usando el CSPRNG del sistema.
  static String generateStrongSecrets() {
    final rng = Random.secure();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%^&*-_+=';
    final pwd = List.generate(24, (_) => chars[rng.nextInt(chars.length)]).join();
    final tokenBytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final apiToken = base64UrlEncode(tokenBytes).replaceAll('=', '');
    final phrase = List.generate(5, (_) => _wordPool[rng.nextInt(_wordPool.length)]).join('-');
    return 'GENERADOR CRIPTOGRÁFICO (CSPRNG local)\n'
        '- Contraseña fuerte (24 chars, ~145 bits):\n  $pwd\n'
        '- Passphrase memorable (5 palabras):\n  $phrase-${rng.nextInt(90) + 10}\n'
        '- Token API / Secreto (256 bits Base64URL):\n  $apiToken';
  }
}
