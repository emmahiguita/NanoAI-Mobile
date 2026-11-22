import 'package:flutter/material.dart';
import '../../engine/messaging/tone_profile.dart';
import '../automation_visual_theme.dart';
import 'nano_personal_tab_padding.dart';

/// QUÉ: controles de tono conectados al perfil, sin estado duplicado.
/// CÓMO: muestra los valores persistidos en una tarjeta Material 3 y delega cambios.
/// POR QUÉ: separar presentación permite adaptar el formulario con tipografía uniforme.
class NanoPersonalStyleCard extends StatelessWidget {
  const NanoPersonalStyleCard({
    super.key,
    required this.tone,
    required this.onChanged,
  });
  final ToneProfile tone;
  final Future<void> Function(ToneProfile) onChanged;

  /// Construye la tarjeta M3 de estilo y tono con títulos y subtítulos consistentes.
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final visual = AutomationVisual.of(context);
    return NanoPersonalM3Card(
      children: [
        Text(
          'Estilo y tono de respuesta',
          style: textTheme.titleMedium?.copyWith(
            color: visual.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Trato formal',
            style: textTheme.titleSmall?.copyWith(
              color: visual.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Desactivado: cercano y natural.',
            style: textTheme.bodySmall?.copyWith(color: visual.textMuted),
          ),
          value: tone.warmth == ToneWarmth.formal,
          onChanged: (v) => onChanged(
            tone.copyWith(warmth: v ? ToneWarmth.formal : ToneWarmth.cercano),
          ),
        ),
        const Divider(height: 1),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Permitir emojis',
            style: textTheme.titleSmall?.copyWith(
              color: visual.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          value: tone.emojis,
          onChanged: (v) => onChanged(tone.copyWith(emojis: v)),
        ),
        const Divider(height: 1),
        const SizedBox(height: 12),
        DropdownButtonFormField<ToneVerbosity>(
          initialValue: tone.verbosity,
          decoration: const InputDecoration(labelText: 'Extensión'),
          items: const [
            DropdownMenuItem(value: ToneVerbosity.breve, child: Text('Breve')),
            DropdownMenuItem(value: ToneVerbosity.media, child: Text('Normal')),
            DropdownMenuItem(
              value: ToneVerbosity.extensa,
              child: Text('Detallada'),
            ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(tone.copyWith(verbosity: v));
          },
        ),
      ],
    );
  }
}
