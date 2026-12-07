import 'package:flutter/material.dart';

String? _lastBuildErrorSignature;

// QUÉ HACE:
// Provee un widget de error resiliente con diseño Material 3 Expressive
// en reemplazo del ErrorWidget por defecto de Flutter.
//
// CÓMO FUNCIONA:
// - Recibe el fallo visual ya reportado por Flutter; no lo corrige ni lo oculta al log.
// - Inyecta un `Directionality` defensivo para garantizar que nunca falle por falta de dirección de texto.
// - Renderiza una cápsula contenida, estilizada con fondo oscuro, borde de advertencia
//   sutil y tipografía Inter, evitando romper la experiencia visual.
//
// POR QUÉ:
// Muestra un estado honesto en lugar del cuadro técnico. La causa debe repararse
// en el componente responsable, nunca declararse solucionada desde ErrorWidget.
Widget buildNanoErrorWidget(FlutterErrorDetails details) {
  final message = details.exceptionAsString();
  // Diferencia fallos con el mismo texto, pero originados en widgets distintos.
  final signature = [
    message,
    details.library ?? '',
    details.context?.toDescription() ?? '',
    details.stack?.toString() ?? '',
  ].join('\n');
  // Conserva el primer registro idéntico sin silenciar trazas de otros orígenes.
  if (_lastBuildErrorSignature != signature) {
    _lastBuildErrorSignature = signature;
    debugPrint('[nano-ui-build-error] $message');
    debugPrintStack(stackTrace: details.stack, maxFrames: 10);
  }
  final isOverlayError =
      message.contains('No Overlay') || message.contains('Overlay widget');

  return _NanoBuildErrorFallback(isOverlayError: isOverlayError);
}

/// Muestra el fallo como un aviso integrado al tema, sin ocultar su registro técnico.
class _NanoBuildErrorFallback extends StatelessWidget {
  const _NanoBuildErrorFallback({required this.isOverlayError});

  final bool isOverlayError;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.error.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: colors.error,
                    size: 17,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      isOverlayError
                          ? 'No se pudo mostrar este control. Vuelve a abrir el panel.'
                          : 'No se pudo cargar este contenido.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
