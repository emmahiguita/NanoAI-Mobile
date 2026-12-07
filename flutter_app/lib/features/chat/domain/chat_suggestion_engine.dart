/// Motor contextual de opciones rápidas para responder sin frases estáticas ni robóticas.
///
/// QUÉ HACE:
/// Genera hasta 3 opciones accionables y naturales a partir de lo que el usuario envió
/// (desde un saludo corto hasta un párrafo grande) y de la respuesta real del asistente.
///
/// CÓMO FUNCIONA:
/// 1. Si la IA plantea una disyuntiva ("¿prefieres A o B?") o pregunta directa, extrae
///    opciones de confirmación/elección reales en lugar de botones genéricos.
/// 2. Si el usuario pegó o dictó un párrafo largo, ofrece acciones útiles sobre ese texto
///    (resumir, redactar contestación, extraer tareas).
/// 3. Rota variantes humanas usando un índice determinista sobre el texto para evitar monotonía.
///
/// POR QUÉ EXISTE:
/// Permite continuar cualquier conversación móvil o en modo horizontal con un solo toque.
class ChatSuggestionEngine {
  const ChatSuggestionEngine();

  /// Deriva 3 opciones contextuales limpias adaptadas a [text] y opcionalmente a [userPrompt].
  static List<String> derive(String text, {String userPrompt = ''}) {
    final cleanReply = text.trim();
    final lower = cleanReply.toLowerCase();
    final userClean = userPrompt.trim();
    final userWords = userClean.isEmpty
        ? 0
        : userClean.split(RegExp(r'\s+')).length;
    final variant = (cleanReply.length + userClean.length) % 3;

    // 1. Si la respuesta contiene una alternativa explícita ("¿X o Y?") o pregunta de confirmación.
    final extracted = _extractChoiceOptions(cleanReply);
    if (extracted.length >= 2) return extracted.take(3).toList(growable: false);

    // 2. Código, scripts o arquitectura técnica.
    if (lower.contains('```') ||
        lower.contains('bash') ||
        lower.contains('código') ||
        lower.contains('función')) {
      return switch (variant) {
        0 => const ['Explícamelo línea por línea', 'Simplificar código', 'Probar en Terminal'],
        1 => const ['¿Qué mejora propones?', 'Detectar posibles bugs', 'Ejecutar en Terminal'],
        _ => const ['Ejemplo práctico de uso', 'Optimizar rendimiento', 'Ver en Terminal'],
      };
    }

    // 3. Diagnóstico de errores, fallos o logs.
    if (lower.contains('error') ||
        lower.contains('falló') ||
        lower.contains('excepción') ||
        lower.contains('bug')) {
      return switch (variant) {
        0 => const ['Aplicar la solución', '¿Por qué ocurre esto?', 'Probar otra vía'],
        1 => const ['Paso a paso para corregirlo', 'Revisar causa raíz', 'Alternativa segura'],
        _ => const ['¿Cómo evitar que vuelva a pasar?', 'Ver diagnóstico rápido', 'Solucionarlo ahora'],
      };
    }

    // 4. Cuando el usuario envió un párrafo largo, correo, mensaje extenso o documento.
    if (userWords >= 38 || cleanReply.length >= 460) {
      return switch (variant) {
        0 => const ['Resumir en 3 puntos clave', 'Redactar respuesta lista', 'Extraer pendientes'],
        1 => const ['Hacerlo más breve y directo', 'Responder en tono cordial', 'Puntos más importantes'],
        _ => const ['Explicarlo en palabras simples', 'Preparar contestación', '¿Qué debo decidir aquí?'],
      };
    }

    // 5. Automatización, WhatsApp, Telegram o pantalla.
    if (lower.contains('whatsapp') ||
        lower.contains('telegram') ||
        lower.contains('automatiz') ||
        lower.contains('notificaci')) {
      return switch (variant) {
        0 => const ['Abrir WhatsApp', 'Redactar un mensaje', 'Ver tareas activas'],
        1 => const ['Abrir Telegram', 'Leer pantalla actual', 'Configurar automatización'],
        _ => const ['Enviar mensaje por voz', 'Revisar notificaciones', 'Volver al inicio'],
      };
    }

    // 6. Saludo corto o arranque de charla: opciones naturales y variadas (cero robóticas).
    if (userWords <= 5 &&
        RegExp(r'\b(hola|buenas|hey|qué tal|que tal|buen día|buenos días)\b', caseSensitive: false)
            .hasMatch('$userClean $cleanReply')) {
      return switch (variant) {
        0 => const ['Ayúdame con un mensaje', '¿Qué hay en mi pantalla?', 'Cuéntame algo útil hoy'],
        1 => const ['Resumen rápido de pendientes', 'Analizar un texto largo', 'Abrir una app'],
        _ => const ['Redactar una idea rápida', 'Revisar cómo funciona algo', 'Practicar por voz'],
      };
    }

    // 7. Si el asistente cerró con una pregunta abierta.
    if (cleanReply.endsWith('?')) {
      return switch (variant) {
        0 => const ['Sí, hazlo así', 'Dame un ejemplo primero', 'Prefiero otra opción'],
        1 => const ['Adelante, continúa', 'Explícame un poco más', 'Cambiemos el enfoque'],
        _ => const ['Sí, me parece bien', 'Muéstrame las opciones', 'Más breve, por favor'],
      };
    }

    // 8. Continuación conversacional variada según contenido.
    return switch (variant) {
      0 => const ['Dame un ejemplo concreto', 'Más corto y al grano', '¿Cuál es el siguiente paso?'],
      1 => const ['Profundiza en lo principal', 'Llévalo a la práctica', 'Otra alternativa'],
      _ => const ['Resúmelo en una frase', '¿Qué me recomiendas elegir?', 'Explicar con detalle'],
    };
  }

  /// Extrae opciones naturales cuando el asistente cierra preguntando entre dos alternativas.
  static List<String> _extractChoiceOptions(String reply) {
    final lastQuestionIdx = reply.lastIndexOf('¿');
    if (lastQuestionIdx < 0 || !reply.endsWith('?')) return const [];
    final question = reply.substring(lastQuestionIdx + 1, reply.length - 1).trim();
    if (question.length > 95) return const [];

    final orMatch = RegExp(
      r'(?:prefieres|quieres|elegimos|usamos|hacemos)\s+(.{3,32}?)\s+o\s+(.{3,32})$',
      caseSensitive: false,
    ).firstMatch(question);
    if (orMatch != null) {
      final optA = _capitalizeClean(orMatch.group(1)!);
      final optB = _capitalizeClean(orMatch.group(2)!);
      if (optA.isNotEmpty && optB.isNotEmpty && optA != optB) {
        return [optA, optB, 'Recomiéndame la mejor'];
      }
    }
    return const [];
  }

  static String _capitalizeClean(String raw) {
    final clean = raw.replaceAll(RegExp(r'^[,;:\s]+|[,.;:!\s]+$'), '').trim();
    if (clean.isEmpty) return '';
    return '${clean[0].toUpperCase()}${clean.substring(1)}';
  }
}
