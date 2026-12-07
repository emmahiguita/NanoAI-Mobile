// nano_assistant_panel_sections.dart — Secciones multimedia y control de parada Material 3.
//
// QUÉ HACE:
// Renderiza filas de descarga multimedia, enlace al gestor de archivos detectados y el
// botón compacto de detención segura; re-exporta [NanoAssistantSuggestionChips].
//
// CÓMO FUNCIONA:
// Usa colores semánticos Material 3 (`colorScheme`), tipografía móvil `Inter` y
// `Semantics` accesible en lugar de `Tooltip` para cero riesgo `"No Overlay"`.
//
// POR QUÉ EXISTE:
// Mantiene cada componente visual del asistente desacoplado y por debajo de 140 líneas (SRP).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'nano_ai_controller.dart';
import 'nano_ai_models.dart' show NanoMediaResource, NanoMediaType;
import 'nano_media_sheet.dart';

export 'nano_assistant_suggestion_chips.dart';

/// Fila compacta de descarga directa de un recurso multimedia detectado.
class NanoMediaDownloadRow extends StatelessWidget {
  const NanoMediaDownloadRow({
    super.key,
    required this.resource,
    this.onDownload,
  });

  final NanoMediaResource resource;
  final VoidCallback? onDownload;

  /// Muestra miniatura, dominio y botón accesible con `Semantics` (sin `Tooltip`).
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final domain = Uri.tryParse(resource.url)?.host ?? 'Multimedia';
    final thumb = resource.thumbnailUrl;
    final showThumb = thumb != null || resource.type == NanoMediaType.image;

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: showThumb
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Image.network(
                  thumb ?? resource.url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.play_circle_fill_rounded,
                    color: scheme.primary,
                  ),
                ),
              ),
            )
          : null,
      title: Text(
        resource.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontFamily: 'Inter', fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${resource.typeLabel} · $domain',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: scheme.onSurfaceVariant),
      ),
      trailing: Semantics(
        button: true,
        label: 'Descargar archivo original',
        child: IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onDownload,
          icon: const Icon(Icons.download_rounded, size: 20),
        ),
      ),
    );
  }
}

/// Acceso compacto a la hoja de recursos multimedia detectados en la sesión.
class NanoMediaManagerLink extends StatelessWidget {
  const NanoMediaManagerLink({super.key, required this.controller});
  final NanoAiController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.detectedMedia.isNotEmpty) {
      return NanoMediaSheet(controller: controller);
    }
    return TextButton(
      onPressed: () => showNanoGlassWindow(
        context: context,
        builder: (_) => NanoMediaSheet(controller: controller),
      ),
      child: Text(
        'Ver archivos detectados',
        style: TextStyle(
          fontFamily: 'Inter',
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Acción compacta para detener de forma segura una consulta o locución en progreso.
class NanoAssistantPrimaryAction extends StatelessWidget {
  const NanoAssistantPrimaryAction({
    super.key,
    required this.busy,
    required this.isMedia,
    required this.onPressed,
    required this.onCancel,
  });

  final bool busy, isMedia;
  final VoidCallback onPressed, onCancel;

  @override
  Widget build(BuildContext context) {
    if (!busy) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Center(
        child: FilledButton.tonalIcon(
          onPressed: onCancel,
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            shape: const StadiumBorder(),
          ),
          icon: const Icon(Icons.stop_circle_outlined, size: 17),
          label: const Text(
            'Detener',
            style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// Fila compacta Material 3 para conceder Accesibilidad o activar teclado Nano Input.
class NanoAssistantAccessRow extends StatelessWidget {
  const NanoAssistantAccessRow({
    super.key,
    required this.showNanoKeyboard,
    required this.onConfigureAccess,
    required this.onOpenKeyboard,
  });

  final bool showNanoKeyboard;
  final VoidCallback onConfigureAccess;
  final VoidCallback onOpenKeyboard;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        FilledButton.tonalIcon(
          onPressed: onConfigureAccess,
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          icon: const Icon(Icons.accessibility_new_rounded, size: 16),
          label: const Text('Accesibilidad'),
        ),
        if (showNanoKeyboard)
          FilledButton.tonalIcon(
            onPressed: onOpenKeyboard,
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            icon: const Icon(Icons.keyboard_alt_outlined, size: 16),
            label: const Text('Nano Input'),
          ),
      ],
    ),
  );
}
