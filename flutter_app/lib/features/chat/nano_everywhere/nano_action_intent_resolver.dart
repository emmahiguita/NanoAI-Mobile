/// Acciones reconocidas del flotante; clasifica órdenes explícitas de texto o voz.
/// QUÉ HACE: evalúa navegación global, ciclo de vida de apps y mensajería.
/// CÓMO: prioriza apps/gestos antes de mensajería para no confundir "abre telegram".
/// POR QUÉ EXISTE: garantiza navegación universal determinista por voz y texto.
enum NanoActionIntent {
  directCommand,
  readScreen,
  whatsApp,
  telegram,
  messenger,
  navBack,
  navHome,
  navRecents,
  navNotifications,
  navQuickSettings,
  tapElement,
  typeText,
  swipe,
  openApp,
  closeApp,
  sendEmail,
  sendSms,
  addCalendarEvent,
  unknown,
}

/// Clasifica órdenes explícitas antes de entregarlas al coordinador existente.
/// No convierte hechos personales ni frases ambiguas en lectura de pantalla.
abstract final class NanoActionIntentResolver {
  static final RegExp _leadPrefix = RegExp(
    r'^(?:(?:(?:oye|hey|hola)\s+)?nano\s*,?\s*)?(?:(?:ya|ahora|listo|por\s+favor)\s*,?\s*)?',
    caseSensitive: false,
  );

  static final RegExp _openAppLead = RegExp(
    r'^(?:abr|abre|abrir|abra|abras|[aá]breme|habre|avre|lanza|lanzar|'
    r'entra\s+al?|entrar\s+al?|ve\s+al?|ir\s+al?|'
    r'cambia\s+al?|cambiar\s+al?|pasa\s+al?|pasar\s+al?|vuelve\s+al?|volver\s+al?|'
    r'regresa\s+al?|regresar\s+al?)\s+\S',
  );

  static final RegExp _chatOpenPattern = RegExp(
    r'^(?:abre|abrir)\s+(?:el\s+chat|chat|la\s+conversaci[oó]n|conversaci[oó]n)\b',
  );

  static final RegExp _exitNanoPattern = RegExp(
    r'^(?:sal|salir|salte|cierra|cerrar|minimiza|minimizar)\s+(?:de\s+)?'
    r'(?:nano(?:\s+ai|\s+mobile)?|el\s+b[uú]ho|b[uú]ho)$',
  );

  static final RegExp _closeAppLead = RegExp(
    r'^(?:cierra|cerrar|sal|salir|salte|minimiza|minimizar)(?:\s|$)',
  );

  static final RegExp _swipeLead = RegExp(
    r'^(?:desliza|deslizar|scroll|baja|bajar|sube|subir)(?:\s|$)',
  );

  /// Prioriza navegación y ciclo de vida de apps antes de mensajería contextual.
  static NanoActionIntent resolve(String clean) {
    final lower = clean
        .toLowerCase()
        .trim()
        .replaceFirst(_leadPrefix, '')
        .replaceAll(RegExp(r'[.!?¡¿]+$'), '')
        .trim();
    if (lower.startsWith('@')) return NanoActionIntent.directCommand;
    if (const ['atrás', 'atras', 'volver', 'back', 'vuelve atrás', 'regresa'].contains(lower)) {
      return NanoActionIntent.navBack;
    }
    if (const ['inicio', 'home', 'ir al inicio', 've al inicio', 'pantalla de inicio'].contains(lower) ||
        _exitNanoPattern.hasMatch(lower)) {
      return NanoActionIntent.navHome;
    }
    if (const ['recientes', 'apps abiertas', 'aplicaciones recientes'].contains(lower)) {
      return NanoActionIntent.navRecents;
    }
    if (const ['notificaciones', 'abre notificaciones', 'abrir notificaciones', 'baja notificaciones'].contains(lower)) {
      return NanoActionIntent.navNotifications;
    }
    if (const ['ajustes rápidos', 'ajustes rapidos', 'panel rápido', 'panel rapido'].contains(lower)) {
      return NanoActionIntent.navQuickSettings;
    }
    if (_closeAppLead.hasMatch(lower)) return NanoActionIntent.closeApp;
    if (_openAppLead.hasMatch(lower) && !_chatOpenPattern.hasMatch(lower)) {
      return NanoActionIntent.openApp;
    }
    if (_swipeLead.hasMatch(lower)) return NanoActionIntent.swipe;
    // Comandos universales (V32) antes de mensajería para no caer en WhatsApp.
    if (RegExp(r'^(?:env[ií]a|manda|crea|redacta|escribe)\s+(?:un\s+)?(?:correo|email|e-mail|mail)\b').hasMatch(lower)) {
      return NanoActionIntent.sendEmail;
    }
    if (RegExp(r'^(?:env[ií]a|manda)\s+(?:un\s+)?(?:sms|texto|mensaje\s+de\s+texto)\b').hasMatch(lower)) {
      return NanoActionIntent.sendSms;
    }
    if (RegExp(r'^(?:crea|agenda|programa|añade|anade|anota)\s+(?:un\s+)?(?:evento|cita|reuni[oó]n|recordatorio)\b').hasMatch(lower)) {
      return NanoActionIntent.addCalendarEvent;
    }
    if (_hasToken(lower, 'telegram|tg')) return NanoActionIntent.telegram;
    if (_hasToken(lower, 'messenger|facebook|fb')) {
      return NanoActionIntent.messenger;
    }
    if (_hasToken(lower, 'whatsapp|wpp') ||
        RegExp(
          r'^(?:env[ií]a(?:le)?|manda(?:le)?|escr[ií]be(?:le)?)\s+'
          r'(?:a\s+)?\S.+(?:\s+que\s+|\s+diciendo\s+|:\s*).+',
        ).hasMatch(lower)) {
      return NanoActionIntent.whatsApp;
    }
    if (RegExp(
      r'^(?:(?:lee|leer|analiza|analizar|describe)\s+(?:la\s+)?pantalla'
      r'|(?:qué|que)\s+(?:hay|ves)\s+en\s+(?:la\s+)?pantalla)$',
    ).hasMatch(lower)) {
      return NanoActionIntent.readScreen;
    }
    if (RegExp(
      r'^(?:toca|tocar|pulsa|pulsar|oprime|oprimir|aprieta|apretar|click|clic|presiona|presionar)\s+\S',
    ).hasMatch(lower)) {
      return NanoActionIntent.tapElement;
    }
    if (RegExp(r'^(?:escribe|escribir|teclea|teclear)\s+\S').hasMatch(lower)) {
      return NanoActionIntent.typeText;
    }
    return NanoActionIntent.unknown;
  }

  /// Extrae el nombre de la aplicación destino de órdenes de apertura o cierre.
  static String extractAppTarget(String clean) {
    final trimmed = clean
        .trim()
        .replaceFirst(_leadPrefix, '')
        .replaceAll(RegExp(r'[.!?¡¿]+$'), '')
        .trim();
    final stripped = trimmed.replaceFirst(
      RegExp(
        r'^(?:abr|abre|abrir|abra|abras|[aá]breme|habre|avre|lanza|lanzar|cierra|cerrar|minimiza|minimizar|'
        r'entra\s+al?|entrar\s+al?|ve\s+al?|ir\s+al?|cambia\s+al?|cambiar\s+al?|'
        r'pasa\s+al?|pasar\s+al?|vuelve\s+al?|volver\s+al?|regresa\s+al?|regresar\s+al?|'
        r'salte\s+de|salir\s+de|sal\s+de|salte|salir|sal)'
        r'(?:\s+(?:la\s+app\s+(?:de\s+)?|la\s+aplicaci[oó]n\s+(?:de\s+)?|app\s+(?:de\s+)?|el\s+|la\s+))?',
        caseSensitive: false,
      ),
      '',
    );
    final target = stripped.trim();
    if (const {
      'nano',
      'nano ai',
      'nanoai',
      'nano mobile',
      'buho',
      'búho',
    }.contains(target.toLowerCase())) {
      return 'dev.nanoai.mobile';
    }
    return target;
  }

  /// Extrae el destinatario (email/nombre) de una orden de correo (V32).
  static String extractEmailTarget(String clean) {
    final m = RegExp(r'(?:correo|email|e-mail|mail)\s+(?:a|para|al)?\s*', caseSensitive: false)
        .firstMatch(clean);
    if (m == null) return '';
    return clean.substring(m.end).trim().split(RegExp(r'\s+')).first;
  }

  /// Extrae el número o contacto destino de una orden de SMS (V32).
  static String extractPhoneTarget(String clean) {
    final m = RegExp(r'(?:sms|texto|mensaje(?:\s+de\s+texto)?)\s+(?:a|para|al)?\s*', caseSensitive: false)
        .firstMatch(clean);
    if (m == null) return '';
    return clean.substring(m.end).trim().split(RegExp(r'\s+')).first;
  }

  /// Traduce una frase de desplazamiento hablada a dirección del GESTO (`up|down|left|right`).
  /// V11: semántica unificada con VoiceKeywordRouter y `VoiceAgentUiTools._swipe`:
  /// "baja" (ver contenido de abajo) exige gesto hacia arriba (`up`); "sube" → `down`.
  static String extractSwipeDirection(String clean) {
    final lower = clean.toLowerCase();
    if (lower.contains('izquierda') || lower.contains('left')) return 'left';
    if (lower.contains('derecha') || lower.contains('right')) return 'right';
    if (lower.contains('baja') ||
        lower.contains('bajar') ||
        lower.contains('abajo') ||
        lower.contains('down')) {
      return 'up';
    }
    return 'down';
  }

  /// Usa palabras completas para que un nombre parecido no elija otra aplicación.
  static bool _hasToken(String text, String alternatives) =>
      RegExp('\\b(?:$alternatives)\\b').hasMatch(text);
}
