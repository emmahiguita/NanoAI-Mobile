// nano_multimedia_composer_modal.dart
//
// QUÉ HACE:
// Despliega el [NanoMultimediaComposer] en una ventana flotante de cristal compacta (GlassSurface).
//
// CÓMO FUNCIONA:
// - Utiliza [showNanoGlassWindow] para mostrar una superficie óptica no modal, translúcida y elegante.
// - Ajusta su tamaño y posición respetando el teclado y la orientación (portrait/landscape).
// - Provee un método estático [show] para ser invocado fácilmente desde notificaciones o botones rápidos.
//
// POR QUÉ:
// Resuelve la apertura del compositor desde notificaciones Android ("open_composer")
// y permite responder rápidamente con fotos, videos, audios o documentos (< 150 líneas).

import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../../../core/widgets/glass_surface.dart';
import 'nano_multimedia_composer.dart';
import 'nano_multimedia_dispatcher.dart';
import 'nano_multimedia_draft.dart';

/// Modal flotante de cristal que aloja el compositor multimedia.
class NanoMultimediaComposerModal extends StatelessWidget {
  const NanoMultimediaComposerModal({
    super.key,
    required this.dispatcher,
    this.title = 'Enviar respuesta multimedia',
    this.recipientName,
    this.initialText,
  });

  final NanoMultimediaDispatcher dispatcher;
  final String title;
  final String? recipientName;
  final String? initialText;

  /// Método de entrada estático para desplegar el modal desde cualquier contexto.
  static Future<bool?> show(
    BuildContext context, {
    required NanoMultimediaDispatcher dispatcher,
    String title = 'Enviar respuesta multimedia',
    String? recipientName,
    String? initialText,
  }) {
    return showNanoGlassWindow<bool>(
      context: context,
      useRootNavigator: true,
      constraints: const BoxConstraints(maxWidth: 420),
      chrome: NanoWindowChrome.contentOwned,
      builder: (modalContext) => NanoMultimediaComposerModal(
        dispatcher: FunctionalMultimediaDispatcher((draft) async {
          final ok = await dispatcher.dispatch(draft);
          // Un envio tardio solo puede cerrar su propio compositor.
          if (ok &&
              modalContext.mounted &&
              ModalRoute.of(modalContext)?.isCurrent == true) {
            Navigator.of(modalContext).pop(true);
          }
          return ok;
        }),
        title: title,
        recipientName: recipientName,
        initialText: initialText,
      ),
    );
  }

  @override
  /// Una sola superficie de cristal aloja cabecera y editor compacto, sin marcos anidados.
  Widget build(BuildContext context) {
    return GlassSurface(
      interactive: false,
      radius: 20,
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Un solo titulo: los destinatarios se gestionan en su menu.
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar ventana',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 2. Compositor multimedia conectado (precarga el destinatario activo si viene de un chat)
            NanoMultimediaComposer(
              compact: true,
              embedded: true,
              dispatcher: dispatcher,
              initialDraft: NanoMultimediaDraft(
                text: initialText ?? '',
                recipients: [
                  if (recipientName != null && recipientName!.trim().isNotEmpty)
                    recipientName!.trim(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
