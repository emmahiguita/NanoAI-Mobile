import 'package:flutter/material.dart';

/// Visor de la **animación oficial de SIATA** (radar / nowcast real).
///
/// QUÉ HACE: Muestra los GIF operacionales de SIATA (radar 1h/3h y nowcast
///           STEPS/EXTRAPOLACIÓN) que son productos profesionales reales.
/// CÓMO FUNCIONA: `Image.network` reproduce el GIF animado dentro de un diálogo
///           con selector de fuente, indicador de carga e interactividad (zoom).
/// POR QUÉ: SIATA no ofrece una capa georreferenciada animada; sus animaciones son
///          imágenes compuestas, así que se muestran en un visor dedicado (off-map).
class NanoSiataAnimationDialog extends StatefulWidget {
  const NanoSiataAnimationDialog({super.key});

  /// Fuentes oficiales de SIATA (radar y nowcast), verificadas en vivo.
  static const List<(String, String)> sources = [
    ('Radar 1 h', 'https://www.siata.gov.co/operacional/radar/Animacion_Radar_1Hora.gif'),
    ('Radar 3 h', 'https://www.siata.gov.co/operacional/radar/Animacion_Radar_3Horas.gif'),
    ('Nowcast STEPS', 'https://www.siata.gov.co/operacional/radar/Nowcast/Animacion_Nowcast_STEPS.gif'),
    ('Nowcast Extrapolación', 'https://www.siata.gov.co/operacional/radar/Nowcast/Animacion_Nowcast_EXTRAPOLATION.gif'),
  ];

  /// Abre el visor como diálogo modal.
  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => const NanoSiataAnimationDialog(),
  );

  @override
  State<NanoSiataAnimationDialog> createState() => _NanoSiataAnimationDialogState();
}

class _NanoSiataAnimationDialogState extends State<NanoSiataAnimationDialog> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = NanoSiataAnimationDialog.sources[_index].$2;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: scheme.surface,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(scheme),
            _sourcePicker(scheme),
            Flexible(
              child: InteractiveViewer(
                minScale: 0.6,
                maxScale: 4,
                child: Image.network(
                  url,
                  key: ValueKey(url),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : const Padding(
                          padding: EdgeInsets.all(28),
                          child: SizedBox.square(
                            dimension: 30,
                            child: CircularProgressIndicator(strokeWidth: 2.6),
                          ),
                        ),
                  errorBuilder: (_, _, _) => Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No se pudo cargar la animación de SIATA.\nRevisa la conexión e inténtalo de nuevo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cabecera con título, marca SIATA y botón de cierre.
  Widget _header(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 6, 4),
    child: Row(
      children: [
        Icon(Icons.animation_rounded, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Animación oficial SIATA',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.onSurface, fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close_rounded, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    ),
  );

  /// Selector de fuente oficial (radar/nowcast).
  Widget _sourcePicker(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: DropdownButtonFormField<int>(
      value: _index,
      isDense: true,
      decoration: const InputDecoration(
        isDense: true,
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      style: TextStyle(color: scheme.onSurface, fontSize: 12.5),
      items: [
        for (var i = 0; i < NanoSiataAnimationDialog.sources.length; i++)
          DropdownMenuItem<int>(value: i, child: Text(NanoSiataAnimationDialog.sources[i].$1)),
      ],
      onChanged: (v) { if (v != null) setState(() => _index = v); },
    ),
  );
}
