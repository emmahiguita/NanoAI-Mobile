import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../nano_profile_helpers.dart';

/// Controles de fondo y campos de tarjeta separados visualmente para portada.
///
/// - QUÉ HACE: Divide con claridad **Fondo** (presets + contraste) y **Tarjeta**
///   (estilo + campos cortos con ejemplos en `hintText` y copia directa de rol).
/// - POR QUÉ: Reduce la densidad del modal y unifica iconos en `CupertinoIcons`.
class NanoProfileCoverControls extends StatelessWidget {
  const NanoProfileCoverControls({
    super.key,
    required this.selectedPreset,
    required this.scrim,
    required this.cardStyle,
    required this.onPresetChanged,
    required this.onScrimChanged,
    required this.onCardStyleChanged,
  });

  final String selectedPreset;
  final double scrim;
  final String cardStyle;
  final ValueChanged<String> onPresetChanged;
  final ValueChanged<double> onScrimChanged;
  final ValueChanged<String> onCardStyleChanged;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Fondo',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kNanoCoverPresets.map((item) {
            return ChoiceChip(
              selected: item.id == selectedPreset,
              label: Text(item.label),
              avatar: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: item.colors),
                ),
              ),
              onSelected: (_) => onPresetChanged(item.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Contraste',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: colors.onSurfaceVariant,
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  showValueIndicator: ShowValueIndicator.never,
                ),
                child: Slider(
                  value: scrim,
                  min: 0.0,
                  max: 0.85,
                  activeColor: colors.primary,
                  onChanged: onScrimChanged,
                ),
              ),
            ),
            Text(
              '${(scrim * 100).round()}%',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        Divider(color: colors.outlineVariant.withValues(alpha: 0.35), height: 22),
        Text(
          'Estilo de tarjeta',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'glass', label: Text('Cristal')),
            ButtonSegment(value: 'minimal', label: Text('Minimal')),
            ButtonSegment(value: 'pill', label: Text('Píldora')),
          ],
          selected: {cardStyle},
          onSelectionChanged: (values) => onCardStyleChanged(values.first),
        ),
      ],
    );
  }
}

/// Campos limpios de título, especialidad y visibilidad de la tarjeta en portada.
class NanoProfileCoverFields extends StatelessWidget {
  const NanoProfileCoverFields({
    super.key,
    required this.title,
    required this.subtitle,
    required this.profileRole,
    required this.showCard,
    required this.onShowCardChanged,
    required this.onApplyRole,
  });

  final TextEditingController title;
  final TextEditingController subtitle;
  final String profileRole;
  final bool showCard;
  final ValueChanged<bool> onShowCardChanged;
  final VoidCallback onApplyRole;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: title,
        maxLength: 45,
        textInputAction: TextInputAction.next,
        style: const TextStyle(fontFamily: 'Inter', fontSize: 14.5),
        decoration: const InputDecoration(
          labelText: 'Título o marca',
          hintText: 'Nano Mobile',
          counterText: '',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: subtitle,
        maxLength: 90,
        maxLines: 2,
        style: const TextStyle(fontFamily: 'Inter', fontSize: 14.5),
        decoration: InputDecoration(
          labelText: 'Especialidad',
          hintText: 'IA · Desarrollo',
          counterText: '',
          border: const OutlineInputBorder(),
          suffixIcon: profileRole.trim().isEmpty
              ? null
              : IconButton(
                  tooltip: 'Copiar rol',
                  icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
                  onPressed: onApplyRole,
                ),
        ),
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: showCard,
        title: const Text('Mostrar tarjeta en portada'),
        onChanged: onShowCardChanged,
      ),
    ],
  );
}
