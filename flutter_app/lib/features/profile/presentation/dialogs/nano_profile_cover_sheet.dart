import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import '../widgets/nano_cover_banner_surface.dart';
import 'nano_profile_cover_controls.dart';

/// Estudio visual en vivo para portada y tarjeta profesional (vertical y horizontal).
///
/// - QUÉ HACE: Renderiza la portada en tiempo real mientras se ajustan degradados,
///   scrim, estilo y textos, adaptándose en 2 columnas cuando el ancho supera 620 dp.
/// - CÓMO SE CONECTA: Delega controles y campos a `nano_profile_cover_controls.dart`
///   y devuelve el [NanoProfileData] actualizado al confirmar.
class NanoProfileCoverSheet extends StatefulWidget {
  const NanoProfileCoverSheet({super.key, required this.initial});
  final NanoProfileData initial;

  static Future<NanoProfileData?> show(
    BuildContext context, {
    required NanoProfileData initial,
  }) => showModalBottomSheet<NanoProfileData>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: NanoThemeExtension.of(context).colors.surface,
    builder: (_) => NanoProfileCoverSheet(initial: initial),
  );

  @override
  State<NanoProfileCoverSheet> createState() => _NanoProfileCoverSheetState();
}

class _NanoProfileCoverSheetState extends State<NanoProfileCoverSheet> {
  late final TextEditingController _title, _subtitle;
  late String _preset, _cardStyle;
  late double _scrim;
  late bool _showCard;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _title = TextEditingController(text: d.cardTitle)..addListener(_markDirty);
    _subtitle = TextEditingController(text: d.cardSubtitle)..addListener(_markDirty);
    _preset = d.coverPreset;
    _scrim = d.coverScrim;
    _cardStyle = d.cardStyle;
    _showCard = d.showCardOnCover;
  }

  void _markDirty() => setState(() => _dirty = true);

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  void _clearCard() {
    _title.clear();
    _subtitle.clear();
    _markDirty();
  }

  void _save() => Navigator.of(context).pop(
    widget.initial.copyWith(
      coverPreset: _preset,
      coverScrim: _scrim,
      cardStyle: _cardStyle,
      cardTitle: _title.text.trim(),
      cardSubtitle: _subtitle.text.trim(),
      showCardOnCover: _showCard,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final hasCard = _showCard &&
        (_title.text.trim().isNotEmpty || _subtitle.text.trim().isNotEmpty);
    final preview = NanoCoverBannerSurface(
      height: 132,
      coverProvider: nanoImageProvider(widget.initial.coverPath),
      presetColors: nanoCoverPresetById(_preset).colors,
      scrim: _scrim,
      borderColor: colors.outlineVariant,
      hasCard: hasCard,
      cardTitle: _title.text,
      cardSubtitle: _subtitle.text,
      cardStyle: _cardStyle,
      accent: colors.primary,
      previewMode: true,
    );
    final controls = NanoProfileCoverControls(
      selectedPreset: _preset,
      scrim: _scrim,
      cardStyle: _cardStyle,
      onPresetChanged: (v) => setState(() {
        _preset = v;
        _dirty = true;
      }),
      onScrimChanged: (v) => setState(() {
        _scrim = v;
        _dirty = true;
      }),
      onCardStyleChanged: (v) => setState(() {
        _cardStyle = v;
        _dirty = true;
      }),
    );
    final fields = NanoProfileCoverFields(
      title: _title,
      subtitle: _subtitle,
      profileRole: widget.initial.role,
      showCard: _showCard,
      onShowCardChanged: (v) => setState(() {
        _showCard = v;
        _dirty = true;
      }),
      onApplyRole: () {
        _subtitle.text = widget.initial.role.trim();
        _markDirty();
      },
    );

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 620;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Portada y tarjeta',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    if (_title.text.isNotEmpty || _subtitle.text.isNotEmpty)
                      TextButton(onPressed: _clearCard, child: const Text('Limpiar')),
                  ],
                ),
                const SizedBox(height: 12),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [preview, const SizedBox(height: 12), controls],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(child: fields),
                    ],
                  )
                else ...[
                  preview,
                  const SizedBox(height: 14),
                  controls,
                  const SizedBox(height: 14),
                  fields,
                ],
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _dirty ? _save : null,
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
