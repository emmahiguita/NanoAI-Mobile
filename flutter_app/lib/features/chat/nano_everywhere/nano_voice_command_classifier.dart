import '../../automation/engine/voice/orchestration/voice_ui_input_keywords.dart';
import '../application/nano_youtube_command_matcher.dart';

/// Clasificador de comandos de voz para navegación universal y control de apps.
///
/// QUÉ HACE: determina si una frase transcrita por voz debe ejecutarse como
/// `NanoMode.action` (control del dispositivo/apps) en lugar de chat conversacional.
/// CÓMO FUNCIONA: verifica primero órdenes de envío activo (`"dale enviar"`,
/// `"oprime enviar"`, `"envía el mensaje"`), prefijos `@` y verbos de control UI.
/// POR QUÉ EXISTE: mantiene `nano_assistant_live.part.dart` limpio (< 200 líneas)
/// y evita que órdenes operativas se respondan como charla de texto.
abstract final class NanoVoiceCommandClassifier {
  static final RegExp _actionLeadPattern = RegExp(
    r'^(?:(?:(?:oye|hey|hola)\s+)?nano\s*,?\s*)?'
    r'(?:(?:ya|ahora|listo|por\s+favor)\s*,?\s*)?'
    r'(?:(?:dentro\s+de|en|por)\s+(?:whatsapp|wpp|wasap|guasap|telegram|telegran)\s*,?\s*)?(?:'
    r'abr|abre|abrir|abra|abras|[aá]breme|habre|avre|lanza|lanzar|'
    r'cierra|cerrar|cierre|sal|salir|salte|minimiza|minimizar|'
    r'entra|entrar|entre|entres|vuelve|volver|regresa|regresar|'
    r've\s+al?|vaya\s+al?|ir\s+al?|cambia\s+al?|cambiar\s+al?|pasa\s+al?|pasar\s+al?|muestra|mostrar|'
    r'atrás|atras|inicio|home|recientes|notificaciones|ajustes\s+r[aá]pidos|'
    r'toca|tocar|pulsa|pulsar|presiona|presionar|oprime|oprimir|aprieta|apretar|pica|picar|'
    r'dale\s+(?:a\s+|al\s+|en\s+)?|click|clic|haz\s+clic(?:k)?|selecciona|seleccionar|'
    r'escribe|escribir|escr[ií]be(?:le)?|teclea|teclear|borra|borrar|limpia|limpiar|m[aá]nda(?:le|lo|la)?|dile|'
    r'desliza|deslizar|scroll|baja|bajar|sube|subir|'
    r'pausa|pausar|reproduce|reproducir|pon\s+|poner\s+|'
    r's[ií],?\s*(?:env[ií]a|confirma|dale)|confirmo|cancela|cancelar|el\s+primero|el\s+segundo|'
    r'lee\s+(?:la\s+)?pantalla|leer\s+(?:la\s+)?pantalla|'
    r'qu[eé]\s+(?:hay|ves)\s+en\s+(?:la\s+)?pantalla|'
    r'env[ií]a(?:lo|la|r)?|enviar|manda|mandar|busca|buscar|busque|busques|navega|'
    r'toma\s+una\s+captura|captura|comparte|compartir'
    r')\b',
    caseSensitive: false,
  );

  /// QUÉ HACE: devuelve `true` si [transcript] expresa una orden directa de control UI/app.
  static bool isActionCommand(String transcript) {
    final clean = transcript.trim();
    if (clean.isEmpty) return false;
    if (clean.startsWith('@') && !clean.startsWith('@@')) return true;
    if (VoiceUiInputKeywords.isSendActiveDraftCommand(clean)) return true;
    if (NanoYouTubeCommandMatcher.tryMatch(clean) != null) return true;
    return _actionLeadPattern.hasMatch(clean.toLowerCase());
  }

  /// QUÉ HACE: limpia prefijos técnicos (`[completed]`, `[error]`) para locución natural TTS.
  static String cleanSpokenFeedback(String raw) => raw
      .replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '')
      .replaceAll(RegExp(r'[*_`#]'), '')
      .trim();
}
