/// Niveles de riesgo canónicos para el Safety Gateway de Nano (Fase 4).
///
/// La confianza del modelo (confidence de Needle) NUNCA debe confundirse
/// con seguridad. Toda acción clasificada en R2 o R3 exige confirmación.
enum NanoToolRiskLevel {
  /// R0: Lectura segura, idempotente y sin efectos secundarios (ej. status, hora).
  r0Read,

  /// R1: Cambio local en dispositivo reversible (ej. abrir app, cambiar tab).
  r1DeviceReversible,

  /// R2: Acción externa visible hacia terceros (WhatsApp, Telegram, Instagram).
  r2ExternalAction,

  /// R3: Destructiva o crítica (eliminar archivos, desinstalar, borrar datos).
  r3Destructive,
}

extension NanoToolRiskResolver on NanoToolRiskLevel {
  static NanoToolRiskLevel resolveForTool(String toolName) {
    final lower = toolName.toLowerCase();
    if (lower.contains('delete') || lower.contains('remove') || lower.contains('kill') || lower.contains('format')) {
      return NanoToolRiskLevel.r3Destructive;
    }
    if (lower.contains('send') || lower.contains('share') || lower.contains('post') || lower.contains('reply') || lower.contains('write_external')) {
      return NanoToolRiskLevel.r2ExternalAction;
    }
    if (lower.contains('click') || lower.contains('tap') || lower.contains('swipe') || lower.contains('open') || lower.contains('launch') || lower.contains('scroll')) {
      return NanoToolRiskLevel.r1DeviceReversible;
    }
    return NanoToolRiskLevel.r0Read;
  }
}
