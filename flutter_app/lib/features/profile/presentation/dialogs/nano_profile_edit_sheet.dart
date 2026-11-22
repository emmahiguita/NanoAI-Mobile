import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../models/nano_profile_data.dart';
import '../nano_profile_helpers.dart';
import 'nano_profile_edit_fields.dart';

/// Modal editorial para editar identidad, bio, etiquetas y contacto del perfil.
///
/// - QUÉ HACE: Gestiona controladores, estado sucio (`_dirty`), confirmación al
///   descartar cambios pendientes (`PopScope`) y normalización al confirmar.
/// - CÓMO SE CONECTA: Delega los campos de entrada a [NanoProfileEditFields] y
///   devuelve el nuevo [NanoProfileData] a `NanoProfilePage`.
/// - POR QUÉ: Protege el trabajo del usuario y libera todos los controladores en `dispose()`.
class NanoProfileEditSheet extends StatefulWidget {
  const NanoProfileEditSheet({
    super.key,
    required this.initial,
    this.initialFocusBio = false,
  });

  final NanoProfileData initial;
  final bool initialFocusBio;

  static Future<NanoProfileData?> show(
    BuildContext context, {
    required NanoProfileData initial,
    bool initialFocusBio = false,
  }) => showModalBottomSheet<NanoProfileData>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: NanoThemeExtension.of(context).colors.surface,
    builder: (_) => NanoProfileEditSheet(
      initial: initial,
      initialFocusBio: initialFocusBio,
    ),
  );

  @override
  State<NanoProfileEditSheet> createState() => _NanoProfileEditSheetState();
}

class _NanoProfileEditSheetState extends State<NanoProfileEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _user, _role, _status;
  late final TextEditingController _bio, _skills, _location, _website, _email;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _name = TextEditingController(text: d.name);
    _user = TextEditingController(text: d.username);
    _role = TextEditingController(text: d.role);
    _status = TextEditingController(text: d.statusBadge);
    _bio = TextEditingController(text: d.bio);
    _skills = TextEditingController(text: d.skills.join(', '));
    _location = TextEditingController(text: d.location);
    _website = TextEditingController(text: d.website);
    _email = TextEditingController(text: d.publicEmail);
  }

  List<TextEditingController> get _controllers =>
      [_name, _user, _role, _status, _bio, _skills, _location, _website, _email];

  void _onFieldChanged() => setState(() => _dirty = true);

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  /// Solicita confirmación antes de cerrar el modal si existen cambios pendientes.
  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar cambios?'),
        content: const Text('Tienes ediciones sin guardar en tu perfil.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  /// Cierra la hoja modal únicamente si el usuario confirma descartar cambios.
  Future<void> _closeIfAllowed() async {
    if (await _confirmDiscard() && mounted) Navigator.of(context).pop();
  }

  /// Valida y normaliza `@usuario`, sitio web y lista de habilidades (máximo 8).
  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final rawWeb = _website.text.trim();
    final web = rawWeb.isEmpty
        ? ''
        : (nanoValidateUrl(rawWeb)?.toString() ?? rawWeb);
    final parsedSkills = _skills.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .take(8)
        .toList();

    Navigator.of(context).pop(
      widget.initial.copyWith(
        name: _name.text.trim(),
        username: nanoNormalizeUsername(_user.text),
        role: _role.text.trim(),
        statusBadge: _status.text.trim(),
        bio: _bio.text.trim(),
        skills: parsedSkills,
        location: _location.text.trim(),
        website: web,
        publicEmail: _email.text.trim(),
      ),
    );
  }

  /// Construye el formulario modal de edición de perfil adaptado a teclado y rotación.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _closeIfAllowed();
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Editar perfil',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _closeIfAllowed,
                        child: const Text('Cancelar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  NanoProfileEditFields(
                    name: _name, user: _user, role: _role, status: _status,
                    bio: _bio, skills: _skills, location: _location,
                    website: _website, email: _email,
                    initialFocusBio: widget.initialFocusBio,
                    onChanged: _onFieldChanged,
                  ),
                  const SizedBox(height: 6),
                  FilledButton(
                    onPressed: _dirty ? _submit : null,
                    child: const Text('Guardar cambios'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
