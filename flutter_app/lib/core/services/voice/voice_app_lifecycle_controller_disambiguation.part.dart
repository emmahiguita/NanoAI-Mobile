part of 'voice_app_lifecycle_controller.dart';

/// Resolución de ambigüedad de apps para `VoiceAppLifecycleController` (V32).
///
/// QUÉ HACE: devuelve los `packageName` candidatos cuando el nombre hablado
/// coincide con varias apps instaladas, para que el orquestador pida elegir por voz.
/// CÓMO FUNCIONA: reutiliza el catálogo real (`InstalledAppCatalog`) y devuelve
/// `[]` si el match es único, inexistente o si el inventario nativo aún no responde.
/// POR QUÉ EXISTE: mantiene `voice_app_lifecycle_controller.dart` < 199 líneas (SRP).
Future<List<String>> _findAppCandidatesFor(String rawApp) async {
  final clean = VoiceAppLifecycleController._cleanTarget(rawApp);
  if (clean.isEmpty) return const [];
  final lower = clean.toLowerCase();
  if (VoiceAppLifecycleController._nanoAliases.contains(lower)) {
    return const [VoiceAppLifecycleController.nanoPackage];
  }
  if (RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+$').hasMatch(clean)) {
    return const [];
  }
  try {
    final match = await VoiceAppLifecycleController._catalog.findApp(clean);
    if (match is AppMatchAmbiguous) {
      return match.candidates.map((a) => a.packageName).toList(growable: false);
    }
  } catch (_) {
    // Fallback silencioso: sin inventario nativo no hay candidatos que ofrecer.
  }
  return const [];
}
