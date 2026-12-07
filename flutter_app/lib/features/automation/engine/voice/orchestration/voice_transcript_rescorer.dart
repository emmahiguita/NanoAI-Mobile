/// Rescorer y corrector fonético contextual N-Best para transcripciones por voz.
///
/// QUÉ HACE: genera listas de vocabulario prioritario (`EXTRA_BIASING_STRINGS`),
/// elige la mejor hipótesis entre alternativas STT y corrige aproximaciones
/// fonéticas de contactos conocidos (ej. `"ven boqui"` -> `"Benboki"`).
/// CÓMO FUNCIONA: normaliza acentos, equivalencias hispanas (`b/v`, `z/s`, `c/s`)
/// y letras repetidas para comparar frases contra la agenda y rutas de Nano.
/// POR QUÉ EXISTE: eleva la precisión sobre nombres propios sin depender de la nube.
library;

import 'voice_transcript_asr_aliases.dart';

abstract final class VoiceTranscriptRescorer {
  static const List<String> _coreHints = [
    'Nano',
    'WhatsApp',
    'Telegram',
    'Navegador',
    'Modelos',
    'Conexiones',
    'Centro de Mensajería',
    'Terminal',
    'Ajustes',
    'YouTube',
    'escribe',
    'envíalo',
    'dale enviar',
    'oprime enviar',
    'envía el mensaje',
    'Emmanuel Higuita',
    'Benboki',
    'Juan Da Harnes',
  ];

  /// Construye hasta 50 pistas deduplicadas combinando secciones de Nano y contactos.
  static List<String> buildBiasingHints({
    Iterable<String> contactNames = const [],
  }) {
    final seen = <String>{};
    final out = <String>[];
    for (final raw in [..._coreHints, ...contactNames]) {
      final clean = raw.trim();
      final key = clean.toLowerCase();
      if (clean.length < 2 || !seen.add(key)) continue;
      out.add(clean);
      if (out.length >= 50) break;
    }
    return out;
  }

  /// Elige la hipótesis con mayor coincidencia ponderada frente al [vocabulary].
  static String pickBestHypothesis(
    List<String> hypotheses,
    Iterable<String> vocabulary,
  ) {
    final clean = [for (final h in hypotheses) h.trim()].where((h) => h.isNotEmpty).toList();
    if (clean.isEmpty) return '';
    if (clean.length == 1) return clean.first;
    final cleanVocab = [
      for (final v in vocabulary)
        if (_normWords(v).length >= 3) (norm: _normWords(v), ph: _phonetic(v)),
    ];
    var best = clean.first;
    var bestScore = -1;
    for (var i = 0; i < clean.length; i++) {
      final candNorm = _normWords(clean[i]);
      final candPh = _phonetic(clean[i]);
      var score = (5 - i).clamp(1, 5);
      for (final item in cleanVocab) {
        if (candNorm.contains(item.norm)) {
          score += 20;
        } else if (candPh.contains(item.ph)) {
          score += 12;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = clean[i];
      }
    }
    return best;
  }

  static String _normWords(String input) {
    const from = 'áàäéèëíìïóòöúùüñ', to = 'aaaeeeiiiooouuun';
    var out = input.trim().toLowerCase();
    for (var i = 0; i < from.length; i++) {
      out = out.replaceAll(from[i], to[i]);
    }
    return out.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Normaliza errores fonéticos de apps/verbos y reemplaza contactos en [knownContacts].
  static String refineTranscript(
    String transcript,
    Iterable<String> knownContacts,
  ) {
    final clean = VoiceTranscriptAsrAliases.normalize(transcript);
    if (clean.isEmpty) return clean;
    final byPhonetic = <String, String>{};
    const commonWords = {
      'nano', 'modelos', 'conexiones', 'terminal', 'ajustes', 'navegador',
      'escribe', 'envialo', 'centro de mensajeria',
    };
    for (final c in knownContacts) {
      final name = c.trim();
      if (commonWords.contains(_normWords(name))) continue;
      final ph = _phonetic(name);
      final isMultiWord = name.contains(' ');
      if (ph.length >= 6 || (isMultiWord && ph.length >= 5)) {
        byPhonetic[ph] = name;
      }
    }
    if (byPhonetic.isEmpty) return clean;

    final words = clean.split(RegExp(r'\s+'));
    for (var size = 3; size >= 1; size--) {
      if (words.length < size) continue;
      for (var i = 0; i <= words.length - size; i++) {
        final slice = words.sublist(i, i + size).join(' ');
        final hit = byPhonetic[_phonetic(slice)];
        if (hit != null && slice.toLowerCase() != hit.toLowerCase()) {
          words.replaceRange(i, i + size, [hit]);
          break;
        }
      }
    }
    return words.join(' ');
  }

  static String _phonetic(String input) {
    const from = 'áàäéèëíìïóòöúùüñ', to = 'aaaeeeiiiooouuun';
    var out = input.trim().toLowerCase();
    for (var i = 0; i < from.length; i++) {
      out = out.replaceAll(from[i], to[i]);
    }
    out = out
        .replaceAll('v', 'b')
        .replaceAll('z', 's')
        .replaceAll(RegExp(r'c(?=[ei])'), 's')
        .replaceAll('qu', 'k')
        .replaceAll('c', 'k')
        .replaceAll(RegExp(r'[^a-z0-9]'), '')
        .replaceAll(RegExp(r'(.)\1+'), r'$1');
    return out;
  }
}
