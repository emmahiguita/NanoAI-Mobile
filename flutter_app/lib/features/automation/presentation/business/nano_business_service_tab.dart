import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/business_profile.dart';
import '../../engine/messaging/tone_profile.dart';
import '../../engine/messaging/tone_profile_providers.dart';
import '../widgets/dialogs/business_presets_sheet.dart';
import '../widgets/dialogs/business_profile_edit_dialog.dart';
import '../widgets/settings_row.dart';
import 'business_sales_messages_editor.dart';
import 'nano_business_sections.dart';

/// Reúne el estilo y las respuestas que usa el agente comercial con iconografía limpia sin fondo.
class NanoBusinessServiceTab extends ConsumerStatefulWidget {
  const NanoBusinessServiceTab({super.key});

  @override
  ConsumerState<NanoBusinessServiceTab> createState() => _ServiceState();
}

class _ServiceState extends ConsumerState<NanoBusinessServiceTab> {
  bool _saving = false;

  /// Serializa cambios de tono y espera el resultado del almacenamiento.
  Future<void> _save(ToneProfile Function(ToneProfile) update) async {
    if (_saving) return;
    final notifier = ref.read(businessToneProfileNotifierProvider.notifier);
    setState(() => _saving = true);
    try {
      await notifier.ready;
      if (!mounted) return;
      await notifier.update(
        update(ref.read(businessToneProfileNotifierProvider)),
      );
    } catch (_) {
      if (mounted) {
        showBusinessNotice(
          context,
          'No se pudo guardar el estilo de atención.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Ofrece opciones explícitas para que pulsar una fila no cambie el tono de inmediato.
  Future<void> _choose<T>(
    String title,
    T current,
    Map<T, String> choices,
    ToneProfile Function(ToneProfile, T) update,
  ) async {
    final value = await showDialog<T>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final entry in choices.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, entry.key),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(entry.value),
                trailing: entry.key == current
                    ? const Icon(CupertinoIcons.checkmark_alt, size: 18)
                    : null,
              ),
            ),
        ],
      ),
    );
    if (value != null && mounted) await _save((tone) => update(tone, value));
  }

  static const _approaches = {
    ToneSales.natural: 'Natural y directo',
    ToneSales.persuasivo: 'Orientado a beneficios y cierre de venta',
  };
  static const _registers = {
    ToneWarmth.cercano: 'Cercano · tuteo',
    ToneWarmth.formal: 'Formal · trato de usted',
  };
  static const _lengths = {
    ToneVerbosity.breve: 'Breve',
    ToneVerbosity.media: 'Intermedia',
    ToneVerbosity.extensa: 'Detallada',
  };

  /// Conecta las preferencias con el perfil comercial y las frases guardadas.
  @override
  Widget build(BuildContext context) {
    final tone = ref.watch(businessToneProfileNotifierProvider);
    final profile = ref.watch(
      businessFactsNotifierProvider.select((facts) => facts.profile),
    );
    final facts = ref.read(businessFactsNotifierProvider.notifier);
    return NanoBusinessList(
      children: [
        NanoBusinessSection(
          'Estilo de atención',
          children: [
            SettingsRow(
              icon: CupertinoIcons.graph_square,
              title: 'Enfoque de venta',
              subtitle: _approaches[tone.sales]!,
              onTap: _saving
                  ? null
                  : () => _choose(
                      'Enfoque de venta',
                      tone.sales,
                      _approaches,
                      (tone, value) =>
                          tone.copyWith(enabled: true, sales: value),
                    ),
            ),
            SettingsRow(
              icon: CupertinoIcons.person_2,
              title: 'Trato al cliente',
              subtitle: _registers[tone.warmth]!,
              onTap: _saving
                  ? null
                  : () => _choose(
                      'Trato al cliente',
                      tone.warmth,
                      _registers,
                      (tone, value) =>
                          tone.copyWith(enabled: true, warmth: value),
                    ),
            ),
            SettingsRow(
              icon: CupertinoIcons.text_alignleft,
              title: 'Extensión de las respuestas',
              subtitle: _lengths[tone.verbosity]!,
              onTap: _saving
                  ? null
                  : () => _choose(
                      'Extensión de las respuestas',
                      tone.verbosity,
                      _lengths,
                      (tone, value) =>
                          tone.copyWith(enabled: true, verbosity: value),
                    ),
            ),
            SwitchListTile.adaptive(
              secondary: const Icon(CupertinoIcons.smiley, size: 20),
              title: const Text('Usar emojis'),
              subtitle: const Text('Aplica a saludos y datos destacados.'),
              value: tone.emojis,
              onChanged: _saving
                  ? null
                  : (value) => _save(
                      (tone) => tone.copyWith(enabled: true, emojis: value),
                    ),
            ),
          ],
        ),
        NanoBusinessSection(
          'Respuestas y perfil',
          children: [
            SettingsRow(
              icon: CupertinoIcons.pencil_outline,
              title: 'Mensajes de ventas',
              subtitle:
                  'Personaliza el saludo, el cierre y la derivación a un asesor.',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const BusinessSalesMessagesEditor(),
                ),
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.square_grid_2x2,
              title: 'Plantilla por rubro',
              subtitle: 'Configura la atención según tu actividad comercial.',
              onTap: () => BusinessPresetsSheet.show(context),
            ),
            if (profile.isConfigured)
              SettingsRow(
                icon: CupertinoIcons.slider_horizontal_3,
                title: 'Editar perfil comercial',
                subtitle: profile.autoReply
                    ? 'Respuestas automáticas, preguntas frecuentes y reglas.'
                    : 'Revisión humana, preguntas frecuentes y reglas.',
                onTap: () => editBusinessValue<BusinessProfile>(
                  context,
                  editor: (_) => BusinessProfileEditDialog(initial: profile),
                  save: facts.setProfile,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
