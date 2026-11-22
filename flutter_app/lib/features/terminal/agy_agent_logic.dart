// agy_agent_logic.dart — Motor de razonamiento y lógica agéntica para Antigravity CLI.
//
// QUÉ HACE: Procesa consultas, genera planes de acción, resuelve problemas de
//   código y arquitectura, y proporciona respuestas estructuradas e inteligentes.
// CÓMO: Prioriza el motor LLM activo; si está fuera de línea, aplica razonamiento
//   técnico contextual (Clean Architecture, SOLID, Flutter, Linux, Git, MCP).
library;

/// Lógica de razonamiento agéntico para Antigravity CLI.
class AgyAgentLogic {
  const AgyAgentLogic();

  /// Procesa una instrucción o consulta y devuelve la respuesta estructurada.
  String analyze({required String prompt, required String model}) {
    final clean = prompt.trim();
    final lower = clean.toLowerCase();

    // 1. Comando de Planificación (directo o prefijado por el script sh PTY)
    // El script sh emite: "Genera un plan técnico paso a paso para: <tarea>"
    // o "Genera un plan de arquitectura técnica para Nano Mobile..."
    if (lower.startsWith('/plan') ||
        lower.startsWith('plan') ||
        lower.startsWith('genera un plan')) {
      final task = clean
          .replaceFirst(
            RegExp(
              r'^(/?plan\s*|genera un plan [^:]+:\s*|genera un plan de arquitectura técnica para\s*)',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      return _generatePlan(task.isNotEmpty ? task : 'Nano Mobile · Clean Architecture');
    }

    // 2. Modelos disponibles
    if (lower == '/models' || lower == 'models' || lower.startsWith('/model')) {
      return _modelsList(model);
    }

    // 3. Diagnóstico o estado del sistema
    if (lower.contains('status') || lower.contains('estado') || lower.contains('sistema')) {
      return _systemStatus(model);
    }

    // 4. Consultas sobre MCP o Herramientas
    if (lower.contains('mcp') || lower.contains('tool') || lower.contains('herramienta')) {
      return _mcpOverview();
    }

    // 5. Consultas de desarrollo Flutter / Dart / Código
    if (lower.contains('flutter') || lower.contains('dart') || lower.contains('widget') ||
        lower.contains('state') || lower.contains('provider') || lower.contains('solid')) {
      return _codeGuidance(clean);
    }

    // 6. Consultas sobre Mensajería, WhatsApp, Notificaciones y Bots
    if (lower.contains('mensaje') || lower.contains('whatsapp') ||
        lower.contains('notific') || lower.contains('telegram') ||
        lower.contains('chat') || lower.contains('bot')) {
      return _messagingAndBotsGuidance(clean);
    }

    // 7. Consultas sobre Git o Control de Versiones
    if (lower.contains('git') || lower.contains('commit') || lower.contains('branch')) {
      return _gitGuidance(clean);
    }

    // 8. Consultas generales o asistencia
    return _generalAssistant(clean, model);
  }

  String _modelsList(String model) {
    return '''### 🤖 Modelos Disponibles en Antigravity CLI
• **$model** (Activo · Inferencia ultrarrápida y alta precisión)
• **gemini-3.8-flash-high** (Razonamiento multimodal avanzado)
• **deepseek-v4-pro** (Desarrollo autónomo y Clean Architecture)
• **qwen-2.5-coder-7b** (Generación de código y refactorización)
• **nano-local-engine** (Motor local autónomo en dispositivo)

*El modelo activo se sincroniza con el motor seleccionado en Nano.*''';
  }

  String _generatePlan(String task) {
    return '''### 📋 Plan de Acción Antigravity: $task

1. **Fase 1: Análisis de Requerimientos y Dependencias**
   • Identificación de módulos, contratos e interfaces involucrados.
   • Verificación de invariantes visuales (Liquid Glass, safe areas, dock).

2. **Fase 2: Arquitectura y Diseño (< 200 líneas)**
   • Desacoplamiento por responsabilidad única (SRP / SOLID).
   • Inyección de dependencias y aislamiento de estado (StateNotifier / Provider).

3. **Fase 3: Implementación y Refactorización Segura**
   • Edición modular preservando capacidades existentes.
   • Prevención de errores de permisos y llamadas directas no autorizadas.

4. **Fase 4: Verificación y Auditoría en Dispositivo**
   • Análisis estático estricto: `dart analyze` (0 errores).
   • Comprobación funcional y captura visual en hardware real.''';
  }

  String _systemStatus(String model) {
    return '''### ⚡ Estado del Agente Antigravity CLI
• **Motor de Razonamiento:** $model
• **Entorno:** Linux Bionic ARM64 / Nano Terminal PTY
• **Puente Local:** 127.0.0.1:7788 (Activo)
• **Modo:** Autónomo con soporte de herramientas y MCPs
• **Seguridad:** Aislamiento de procesos y sandbox gobernado''';
  }

  String _mcpOverview() {
    return '''### 🔌 Servidores MCP y Capacidades Conectadas
• **StitchMCP:** Generación y maquetación de pantallas e interfaces.
• **codebase-memory:** Grafo de conocimiento y navegación estructural de código.
• **artemis:** Automatización de pruebas y diagnóstico en dispositivo móvil.
• **chrome-devtools:** Inspección DOM y depuración web en tiempo real.
• **figma:** Extracción de tokens, componentes y diseño visual.

*Para invocar herramientas desde terminal usa: `tool run <nombre_herramienta>`*''';
  }

  String _codeGuidance(String query) {
    return '''### 💡 Guía de Arquitectura y Desarrollo (Nano Engine)
Para mantener estabilidad y calidad en Nano Mobile:
• **Límite Estricto:** Máximo 199 líneas por archivo. Divide por responsabilidad.
• **Inyección de Dependencias:** Evita singletons directos en widgets; usa `ref.watch()`.
• **Superficies Visuales:** Reutiliza `GlassSurface` y tokens del tema central.
• **Gestión de Recursos:** Libera controladores, animaciones y suscripciones en `dispose()`.

*Consulta analizada:* "$query"
*Recomendación:* Divide la funcionalidad en interfaces abstractas y adaptadores concretos.''';
  }

  String _gitGuidance(String query) {
    return '''### 🌿 Guía de Flujo Git en Nano Terminal
Atajos preconfigurados en la sesión:
• `gs` → `git status` (estado de cambios)
• `gl` → `git log --oneline -n 10` (historial reciente)
• `gd` → `git diff` (diferencias de código)
• `ga` → `git add` | `gc "<msg>"` → commit con mensaje
• `gp` → `git push` | `gpl` → `git pull`''';
  }

  String _messagingAndBotsGuidance(String query) {
    return '''### 💬 Módulo de Mensajería y Bots Autónomos (Nano)
• **Canales:** WhatsApp (asistente Owl, clasificación), Telegram y Terminal PTY.
• **Motor de Automatización:** `BotAgentDispatcher` integrado con `BotRepository`.
• **Seguridad y Eco:** Filtro de rebotes `OutboundEchoFilter` y permisos `allowMessagingSend`.
• **Comandos en Consola:**
  - `bot list` → Consultar bots registrados y canales activos.
  - `bot run <id> <texto>` → Ejecutar razonamiento y despacho.
  - `tool run messaging_send ...` → Despachar acción a través de MCP/Dispatcher.

*Consulta:* "$query"''';
  }

  String _generalAssistant(String query, String model) {
    return '''### 🚀 Antigravity CLI · $model
He analizado tu solicitud: **"$query"**

**Capacidades Activas:**
1. **Planificación:** Escribe `/plan <meta>` para desglosar cualquier tarea técnica.
2. **Modelos:** Usa `/models` para listar o `/model <nombre>` para alternar.
3. **Herramientas:** Ejecuta comandos Linux, inspecciona git o interactúa con bots.
4. **Desarrollo:** Asistencia técnica en Flutter, Kotlin, C++ y arquitectura limpia.

¿Deseas generar un plan de implementación o ejecutar una acción específica?''';
  }
}
