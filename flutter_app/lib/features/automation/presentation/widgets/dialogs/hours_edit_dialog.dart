// hours_edit_dialog.dart
//
// QUÉ HACE:
// Diálogo profesional con Material Expressive 3 para configuración de horarios comerciales y política fuera de servicio.
//
// CÓMO FUNCIONA:
// - Provee campos desglosados (semana, sábados, domingos/festivos, fuera de horario) o texto libre directo.
// - Utiliza DialogContainerShell para ajustar la altura y márgenes en Landscape y Portrait (< 160 líneas).
//
// POR QUÉ:
// Mantiene el diseño usable, legible y compacto en cualquier tamaño o rotación de pantalla (SOLID - SRP).

import 'package:flutter/material.dart';
import 'guided_fact_dialog.dart';

class HoursEditDialog extends StatefulWidget {
  final String initial;
  const HoursEditDialog({super.key, required this.initial});

  @override
  State<HoursEditDialog> createState() => _HoursEditDialogState();
}

class _HoursEditDialogState extends State<HoursEditDialog> {
  late final TextEditingController _weekdays,
      _saturdays,
      _sundays,
      _offHoursPolicy,
      _rawController;
  bool _isRawMode = false;

  /// Conserva horarios existentes y deja vacías las franjas que faltan.
  @override
  void initState() {
    super.initState();
    _rawController = TextEditingController(text: widget.initial);
    _weekdays = TextEditingController();
    _saturdays = TextEditingController();
    _sundays = TextEditingController();
    _offHoursPolicy = TextEditingController();
    _isRawMode = widget.initial.trim().isNotEmpty;
    _initFromText(widget.initial);
  }

  void _initFromText(String text) {
    String wk = '', sat = '', sun = '', offH = '';

    final clean = text.trim();
    if (clean.isNotEmpty) {
      for (final p in clean.split(RegExp(r'\r?\n'))) {
        final lower = p.toLowerCase();
        if (lower.startsWith('de lunes a viernes:')) {
          wk = p.substring('de lunes a viernes:'.length).trim();
        } else if (lower.startsWith('sábados:')) {
          sat = p.substring('sábados:'.length).trim();
        } else if (lower.startsWith('domingos y festivos:')) {
          sun = p.substring('domingos y festivos:'.length).trim();
        } else if (lower.startsWith('fuera de horario:')) {
          offH = p.substring('fuera de horario:'.length).trim();
        } else {
          offH = [offH, p.trim()].where((part) => part.isNotEmpty).join('\n');
        }
      }
    }
    _weekdays.text = wk;
    _saturdays.text = sat;
    _sundays.text = sun;
    _offHoursPolicy.text = offH;
  }

  @override
  void dispose() {
    _weekdays.dispose();
    _saturdays.dispose();
    _sundays.dispose();
    _offHoursPolicy.dispose();
    _rawController.dispose();
    super.dispose();
  }

  String _buildConsolidated() {
    final schedule = {
      'De lunes a viernes': _weekdays.text.trim(),
      'Sábados': _saturdays.text.trim(),
      'Domingos y festivos': _sundays.text.trim(),
      'Fuera de horario': _offHoursPolicy.text.trim(),
    };
    return [
      for (final entry in schedule.entries)
        if (entry.value.isNotEmpty) '${entry.key}: ${entry.value}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    return GuidedFactDialog(
      title: 'Horario de atención',
      icon: Icons.schedule_rounded,
      isRawMode: _isRawMode,
      rawController: _rawController,
      rawHint:
          'Ej. De lunes a sábado, de 8:00 a. m. a 8:00 p. m. Cerrado los domingos.',
      onToggleMode: () {
        if (!_isRawMode) {
          _rawController.text = _buildConsolidated();
        } else {
          _initFromText(_rawController.text);
        }
        setState(() => _isRawMode = !_isRawMode);
      },
      onSave: () {
        final result = _isRawMode
            ? _rawController.text.trim()
            : _buildConsolidated();
        Navigator.of(context).pop(result);
      },
      guidedFields: [
        GuidedFactField(
          controller: _weekdays,
          label: 'De lunes a viernes',
          hint: 'Ej. 8:00 AM a 6:00 PM',
        ),
        const SizedBox(height: 8),
        GuidedFactField(
          controller: _saturdays,
          label: 'Sábados',
          hint: 'Ej. 9:00 AM a 2:00 PM o Cerrado',
        ),
        const SizedBox(height: 8),
        GuidedFactField(
          controller: _sundays,
          label: 'Domingos y festivos',
          hint: 'Ej. Cerrado o 10:00 AM a 2:00 PM',
        ),
        const SizedBox(height: 8),
        GuidedFactField(
          controller: _offHoursPolicy,
          label: 'Fuera de horario',
          hint: 'Ej. Responderemos a primera hora al abrir',
        ),
      ],
    );
  }
}
