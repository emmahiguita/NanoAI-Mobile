/// Tipos base, selector grounded y contrato de auto-reparación compartidos por
/// los resolvedores de superficies UI reales (`InputSurfaceResolver`,
/// `ActionSurfaceResolver`, `EntityActionSurfaceResolver`, `EntityInputSurfaceResolver`).
library;

import 'semantic/nano_ui_object.dart';
import 'semantic/screen_graph.dart';

/// Superficie UI grounded: objeto observado + selector para re-encontrarlo en
/// el ejecutor + motivo de selección para diagnóstico honesto.
class ResolvedSurface {
  final NanoUiObject object;
  final String selector;
  final String reason;

  const ResolvedSurface(this.object, this.selector, this.reason);
}

/// Intención de la superficie editable. `any` queda para consumidores genéricos;
/// las acciones mutantes deben pedir una superficie específica (`message`/`search`).
enum InputSurfaceKind { any, message, search }

/// Construye el selector más estable posible: `id` > `text` > `desc` > `label` > `editable=true`.
String surfaceSelectorFor(NanoUiObject o) {
  if (o.resourceId.isNotEmpty) return 'id=${o.resourceId}';
  if (o.text.isNotEmpty) return 'text=${o.text}';
  if (o.description.isNotEmpty) return 'desc=${o.description}';
  if (o.label.isNotEmpty) return 'text=${o.label}';
  return 'editable=true';
}

/// Normaliza etiquetas de UI colapsando espacios y pasando a minúsculas para comparar.
String normalizeSurfaceText(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Contrato de respaldo para auto-reparación cuando los selectores estáticos fallan (DIP).
abstract interface class SurfaceHealerFallback {
  ResolvedSurface? tryHealInput(
    ScreenGraph graph, {
    required InputSurfaceKind kind,
  });

  ResolvedSurface? tryHealAction(
    ScreenGraph graph, {
    required String actionKind,
  });
}

/// Instancia global activa para auto-reparación perceptual ante cambios de interfaz.
SurfaceHealerFallback? globalSurfaceAutoHealer;

/// Registra un [SurfaceHealerFallback] global usado cuando no se inyecta uno local.
void registerGlobalSurfaceHealer(SurfaceHealerFallback healer) {
  globalSurfaceAutoHealer = healer;
}
