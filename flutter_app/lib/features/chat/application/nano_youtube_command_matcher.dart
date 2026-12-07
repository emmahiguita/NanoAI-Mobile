// nano_youtube_command_matcher.dart — Parser nivel Alexa de comandos de música para YouTube en Nano Browser.
//
// QUÉ HACE:
// Reconoce frases naturales en español/spanglish para:
// - Reproducir cualquier canción ("pon...", "quiero escuchar...", "reproduce...").
// - Buscar sin reproducir ("busca en youtube...").
// - Leer resultados visibles ("lee los resultados", "qué canciones ves").
// - Elegir por posición ("pon la primera", "reproduce el segundo", "pon el 3").
// - Hacer scroll en el navegador ("baja en youtube", "sube en el navegador").
// - Pausar ("pausa la música") o abrir Nano Browser ("abre el navegador").
//
// CÓMO FUNCIONA:
// Normaliza puntuación, descarta comandos de sistema/mensajería con [_nonMusicGuardRe]
// y traduce primero comandos de listado, scroll y selección ordinal antes de búsquedas.
//
// POR QUÉ EXISTE:
// Unifica Inicio, Chat y Voz sin duplicar regex (DRY/SRP, < 150 líneas).
library;

import '../../automation/engine/voice/orchestration/voice_action_models.dart';

abstract final class NanoYouTubeCommandMatcher {
  static final _pauseRe = RegExp(
    r'^(?:pausa|pausar|det[eé]n|detener)(?:\s+(?:el\s+|la\s+)?(?:video|m[uú]sica|canci[oó]n|reproducci[oó]n))?$',
  );

  static final _openBrowserRe = RegExp(
    r'^(?:abre|abrir|entra\s+a)\s+(?:el\s+)?(?:navegador|nano\s+browser)$',
  );

  /// "abre youtube" sin más: abrir YouTube DENTRO de Nano Browser (nunca la app externa).
  static final _openYouTubeRe = RegExp(
    r'^(?:abre|abrir|entra\s+a|ve\s+a)\s+(?:la\s+)?(?:app\s+(?:de\s+)?)?youtube$',
    caseSensitive: false,
  );

  static final _listResultsRe = RegExp(
    r'^(?:lee|dime|muestra|qu[eé]\s+(?:(?:canciones|videos|resultados|opciones)\s+(?:ves|hay|salen|aparecen)|(?:ves|hay|sale|aparece))|cu[aá]les\s+(?:son|ves|hay))\s*(?:los\s+resultados|las\s+canciones|los\s+videos|las\s+opciones)?(?:\s+en\s+youtube)?$',
  );

  static final _scrollRe = RegExp(
    r'^(baja|sube|desliza\s+(?:hacia\s+)?(?:abajo|arriba)|scroll\s+(?:abajo|arriba))\s+(?:en\s+)?(?:youtube|nano(?:\s+browser)?|el\s+navegador)$',
  );

  static final _ordinalSelectRe = RegExp(
    r'^(?:pon|ponme|reproduce|abre|selecciona|elige)?\s*(?:el|la)?\s*(?:resultado|opci[oó]n|canci[oó]n|video|n[uú]mero)?\s*(primer[oa]?|segund[oa]|tercer[oa]?|cuart[oa]|quint[oa]|1|2|3|4|5)(?:\s+en\s+(?:youtube|nano))?$',
  );

  static final _nonMusicGuardRe = RegExp(
    r'\b(?:alarma|temporizador|timer|linterna|flashlight|volumen|brillo|wifi|bluetooth|datos|whatsapp|telegram|gmail|correo)\b',
    caseSensitive: false,
  );

  static final _playOrSearchRe = RegExp(
    r'^(?:'
    r'(?:abre|abrir|entra\s+a)\s+youtube\s+y\s+(?:busca|pon|ponme|reproduce)|'
    r'busca(?:\s+en\s+youtube)?\s+y\s+(?:reproduce|pon)|'
    r'b[uú]scame|busca\s+en\s+youtube|'
    r'dale\s+play\s+a|play|'
    r'ponme|pon|poner|reprod[uú]ceme|reproduce|reproducir|'
    r'quiero\s+escuchar|escuchar|escucha|toca|suena'
    r')\s+(.+)$',
    caseSensitive: false,
  );

  static final _leadingWrapperRe = RegExp(
    r'^(?:la\s+canci[oó]n(?:\s+de)?|el\s+tema(?:\s+de)?|el\s+video(?:\s+de)?)\s+',
    caseSensitive: false,
  );

  static final _trailingSuffixRe = RegExp(
    r'(?:\s+(?:por\s+favor|porfa|ahora|y\s+reprod[uú]cel[oa]|y\s+ponl[oa]|en\s+(?:youtube|nano(?:\s+browser)?|el\s+navegador)))+$',
    caseSensitive: false,
  );

  /// Intenta interpretar [raw] como una operación sobre Nano Browser / YouTube.
  static VoiceActionOperation? tryMatch(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final lower = clean.toLowerCase().replaceAll(RegExp(r'[.!?¡¿]+$'), '').trim();

    if (_pauseRe.hasMatch(lower)) {
      return VoiceActionOperation(kind: VoiceActionKind.pauseVideo);
    }
    if (_openBrowserRe.hasMatch(lower)) {
      return VoiceActionOperation(kind: VoiceActionKind.openNanoBrowser);
    }
    if (_openYouTubeRe.hasMatch(lower)) {
      return VoiceActionOperation(
        kind: VoiceActionKind.openNanoBrowser,
        query: 'https://m.youtube.com',
      );
    }
    if (_listResultsRe.hasMatch(lower)) {
      return VoiceActionOperation(kind: VoiceActionKind.listYouTubeResults);
    }
    final scrollMatch = _scrollRe.firstMatch(lower);
    if (scrollMatch != null) {
      final dir = scrollMatch.group(1) ?? '';
      final isUp = dir.contains('sube') || dir.contains('arriba');
      return VoiceActionOperation(
        kind: VoiceActionKind.scrollYouTube,
        query: isUp ? 'up' : 'down',
      );
    }
    final ordMatch = _ordinalSelectRe.firstMatch(lower);
    if (ordMatch != null) {
      final idx = _ordinalToIndex(ordMatch.group(1) ?? '');
      if (idx != null) {
        return VoiceActionOperation(
          kind: VoiceActionKind.playVideo,
          query: '#result:$idx',
        );
      }
    }
    if (_nonMusicGuardRe.hasMatch(lower)) return null;

    final match = _playOrSearchRe.firstMatch(lower);
    if (match == null) return null;

    var query = (match.group(1) ?? '').trim();
    query = query.replaceAll(_trailingSuffixRe, '').trim();
    query = query.replaceFirst(_leadingWrapperRe, '').trim();
    if (query.isEmpty) return null;

    final searchOnly =
        lower.startsWith('busca en youtube') &&
        !lower.contains('reproduc') &&
        !lower.contains(' y pon');
    return VoiceActionOperation(
      kind: searchOnly ? VoiceActionKind.searchYouTube : VoiceActionKind.playVideo,
      query: query,
    );
  }

  static int? _ordinalToIndex(String token) {
    if (token.startsWith('primer') || token == '1') return 1;
    if (token.startsWith('segund') || token == '2') return 2;
    if (token.startsWith('tercer') || token == '3') return 3;
    if (token.startsWith('cuart') || token == '4') return 4;
    if (token.startsWith('quint') || token == '5') return 5;
    return null;
  }
}
