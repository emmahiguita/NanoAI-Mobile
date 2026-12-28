// browser_downloads_loading_shimmer.dart
//
// QUÉ HACE:
// Renderiza un efecto de carga Material 3 Expressive (barra de progreso lineal +
// tarjetas skeleton con pulso suave) mientras se indexan los MP3 locales, géneros y caché.
//
// CÓMO FUNCIONA:
// Usa un único `AnimationController` repetido con `Tween(0.35..0.80)`, respeta
// `MediaQuery.disableAnimationsOf(context)` y se libera en `dispose()`.
//
// POR QUÉ EXISTE:
// Evita destellos vacíos al abrir Descargas y mantiene `browser_downloads_sheet.dart` < 200L.

import 'package:flutter/material.dart';

class BrowserDownloadsLoadingShimmer extends StatefulWidget {
  const BrowserDownloadsLoadingShimmer({super.key});

  @override
  State<BrowserDownloadsLoadingShimmer> createState() =>
      _BrowserDownloadsLoadingShimmerState();
}

class _BrowserDownloadsLoadingShimmerState
    extends State<BrowserDownloadsLoadingShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  @override
  void initState() {
    super.initState();
    _ctrl.repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ctrl.isAnimating) _ctrl.stop();

    return Column(
      children: [
        LinearProgressIndicator(
          minHeight: 3,
          color: cs.primary,
          backgroundColor: cs.primaryContainer.withValues(alpha: 0.3),
        ),
        Expanded(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final alpha = reduced ? 0.55 : (0.35 + _ctrl.value * 0.40);
              final fill = cs.surfaceContainerHighest.withValues(alpha: alpha);
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                itemCount: 5,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, _) => Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(height: 13, width: 170, decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(6))),
                            const SizedBox(height: 8),
                            Container(height: 10, width: 115, decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(6))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
