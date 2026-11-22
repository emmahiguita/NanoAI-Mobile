import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import 'nano_profile_text_field.dart';

/// Modal editorial para agregar o editar una red social con autocompletado `@usuario`.
///
/// - QUÉ HACE: Permite escribir `@usuario` o pegar una URL completa, muestra en vivo
///   el enlace normalizado resultante, admite etiqueta opcional y bloquea duplicados.
/// - POR QUÉ: Reduce errores de tipeo en móvil y mantiene la lista de redes limpia.
class NanoProfileSocialSheet extends StatefulWidget {
  const NanoProfileSocialSheet({
    super.key,
    this.existing,
    required this.existingUrls,
  });

  final NanoSocialLink? existing;
  final Set<String> existingUrls;

  static Future<NanoSocialLink?> show(
    BuildContext context, {
    NanoSocialLink? existing,
    required Set<String> existingUrls,
  }) => showModalBottomSheet<NanoSocialLink>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: NanoThemeExtension.of(context).colors.surface,
    builder: (_) => NanoProfileSocialSheet(
      existing: existing,
      existingUrls: existingUrls,
    ),
  );

  @override
  State<NanoProfileSocialSheet> createState() => _NanoProfileSocialSheetState();
}

class _NanoProfileSocialSheetState extends State<NanoProfileSocialSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _network;
  late final TextEditingController _custom;
  late final TextEditingController _label;
  late final TextEditingController _input;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _network = ex == null
        ? 'Instagram'
        : kNanoSocialNetworks.contains(ex.platform)
        ? ex.platform
        : 'Otra';
    _custom = TextEditingController(
      text: ex != null && !kNanoSocialNetworks.contains(ex.platform) ? ex.platform : '',
    );
    _label = TextEditingController(text: ex?.label ?? '');
    _input = TextEditingController(text: ex?.url ?? '');
  }

  @override
  void dispose() {
    _custom.dispose();
    _label.dispose();
    _input.dispose();
    super.dispose();
  }

  Uri? get _resolved => nanoBuildSocialUrl(_network, _input.text);

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final resolved = _resolved;
    if (resolved == null) return;
    Navigator.of(context).pop(
      NanoSocialLink(
        platform: _network == 'Otra' ? _custom.text.trim() : _network,
        url: resolved.toString(),
        label: _label.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final preview = _resolved?.toString();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.existing == null ? 'Agregar red social' : 'Editar red social',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _network,
                decoration: const InputDecoration(
                  labelText: 'Plataforma',
                  border: OutlineInputBorder(),
                ),
                items: kNanoSocialNetworks
                    .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                    .toList(),
                onChanged: (value) => setState(() => _network = value ?? _network),
              ),
              const SizedBox(height: 12),
              if (_network == 'Otra')
                NanoProfileTextField(
                  controller: _custom,
                  label: 'Nombre',
                  hint: 'Nombre de la plataforma',
                  maxLength: 35,
                  onChanged: () => setState(() {}),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Escribe el nombre de la plataforma'
                      : null,
                ),
              NanoProfileTextField(
                controller: _label,
                label: 'Etiqueta',
                hint: 'Personal, Estudio…',
                maxLength: 24,
                onChanged: () => setState(() {}),
              ),
              NanoProfileTextField(
                controller: _input,
                label: 'Usuario o enlace',
                hint: nanoSocialHint(_network),
                maxLength: 300,
                keyboard: TextInputType.url,
                action: TextInputAction.done,
                onChanged: () => setState(() {}),
                validator: (v) {
                  final built = nanoBuildSocialUrl(_network, v ?? '');
                  if (built == null) return 'Introduce un @usuario o una URL válida';
                  final normalized = built.toString().toLowerCase();
                  final oldUrl = widget.existing?.url.toLowerCase();
                  if (normalized != oldUrl && widget.existingUrls.contains(normalized)) {
                    return 'Este enlace ya existe';
                  }
                  return null;
                },
              ),
              if (preview != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _submit,
                child: const Text('Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
