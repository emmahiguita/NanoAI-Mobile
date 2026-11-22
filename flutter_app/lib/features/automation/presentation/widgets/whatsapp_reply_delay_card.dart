/// WA-REPLY-DELAY-CARD-01 — Configuración visual de delay y pausa humana de respuesta.
///
/// **QUÉ HACE:**
/// Permite al usuario configurar el tiempo de espera (delay en segundos) antes de que
/// Nano despache una respuesta automática en WhatsApp, simulando lectura y escritura humana.
///
/// **CÓMO FUNCIONA:**
/// Se conecta reactivamente a `settingsProvider` para leer y persistir `waReplyDelaySeconds`
/// mediante un control deslizante M3 y chips de preajuste rápido (0s, 3s, 5s, 10s, 15s).
///
/// **POR QUÉ:**
/// Usa iconografía limpia sin contenedor de fondo y ubica la etiqueta de tiempo debajo del
/// título para impedir que el texto se comprima en vertical en pantallas móviles.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/settings_provider.dart';
import '../automation_visual_theme.dart';

class WhatsAppReplyDelayCard extends ConsumerWidget {
  const WhatsAppReplyDelayCard({super.key});

  static const _presets = [0, 3, 5, 10, 15];

  /// Formatea el tiempo seleccionado con una etiqueta semántica legible.
  String _formatDelayLabel(int seconds) {
    if (seconds == 0) return 'Inmediato · 0 seg';
    if (seconds <= 3) return '$seconds seg · Humano rápido';
    if (seconds <= 5) return '$seconds seg · Recomendado';
    if (seconds <= 10) return '$seconds seg · Pausa reflexiva';
    return '$seconds seg · Pausa extendida';
  }

  /// Construye la tarjeta M3 con icono limpio sin fondo y jerarquía tipográfica.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final delaySeconds = settings.waReplyDelaySeconds;
    final theme = Theme.of(context);
    final visual = AutomationVisual.of(context);

    return Card.filled(
      color: visual.surface,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: visual.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: SizedBox.square(
                    dimension: 24,
                    child: Center(
                      child: Icon(
                        CupertinoIcons.timer,
                        color: visual.text,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pausa de envío (delay humano)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: visual.text,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: visual.accentSoft,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: visual.accent.withValues(alpha: 0.32),
                          ),
                        ),
                        child: Text(
                          _formatDelayLabel(delaySeconds),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: visual.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Simula el tiempo que tarda una persona en leer y redactar el mensaje en WhatsApp antes de enviarlo. Evita respuestas automáticas instantáneas.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: visual.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: visual.accent,
                thumbColor: visual.accent,
                overlayColor: visual.accent.withValues(alpha: 0.16),
                padding: const EdgeInsets.symmetric(vertical: 6),
              ),
              child: Slider(
                value: delaySeconds.toDouble().clamp(0, 30),
                min: 0,
                max: 30,
                divisions: 30,
                label: '$delaySeconds s',
                onChanged: (val) {
                  final sec = val.round();
                  ref
                      .read(settingsProvider.notifier)
                      .setWaReplyDelaySeconds(sec);
                },
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Preajustes:',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: visual.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final p in _presets)
                  ChoiceChip(
                    label: Text(
                      p == 0 ? '0s (Off)' : '${p}s',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: delaySeconds == p
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    selected: delaySeconds == p,
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      if (selected) {
                        ref
                            .read(settingsProvider.notifier)
                            .setWaReplyDelaySeconds(p);
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Pausa configurada en ${p == 0 ? '0s (inmediata)' : '$p segundos'}.',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
