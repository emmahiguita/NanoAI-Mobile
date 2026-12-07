// nano_qa_driver.dart — Contratos abstractos de ejecución QA móvil y web.
//
// QUÉ HACE:
// Define las interfaces [NanoQaDriver] (operaciones base de interacción) y
// [NanoQaExtendedDriver] (esperas reactivas por paquete/estabilidad, scroll y evidencia PNG).
//
// CÓMO FUNCIONA:
// [NanoQaStepRunner] depende únicamente de estas interfaces (DIP), permitiendo usar
// [NanoAccessibilityQaDriver] en producción y drivers simulados en pruebas unitarias.
//
// POR QUÉ EXISTE:
// Desacopla los contratos de driver de la lógica de ejecución y mantiene `< 200` líneas (SRP).
library;

/// Puerto base de ejecución real o simulada para [NanoQaStepRunner].
abstract interface class NanoQaDriver {
  Future<bool> openApp(String appOrPackage);
  Future<bool> openUrl(String url);
  Future<bool> tapText(String text);
  Future<bool> tapById(String resourceId);
  Future<bool> typeText(String text);
  Future<bool> clearText();
  Future<bool> swipe(String direction);
  Future<bool> pressBack();
  Future<bool> waitForVisible(String text, {int timeoutMs = 5000});
  Future<bool> isTextVisible(String text);
  Future<bool> closeApp(String appOrPackage);
  Future<Map<String, dynamic>?> takeSnapshot();
}

/// Extensión opcional de [NanoQaDriver] para esperas reactivas, scroll y evidencia atómica.
abstract interface class NanoQaExtendedDriver implements NanoQaDriver {
  Future<bool> waitForPackage(String packageName, {int timeoutMs = 5000});
  Future<bool> waitForIdle({int timeoutMs = 1500});
  Future<bool> isIdVisible(String resourceId);
  Future<bool> scrollToText(String text, {String direction = 'up', int maxScrolls = 5});
  Future<bool> submitInput({String expectedPackage = ''});
  Future<bool> tapAt(int x, int y);
  Future<bool> longPressAt(int x, int y, {int durationMs = 600});
  Future<bool> delay({int timeoutMs = 1000});
  Future<({Map<String, dynamic>? snapshot, String? evidencePath})> captureEvidenceSnapshot({
    String prefix = 'qa',
  });
}
