import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart';
import '../../application/account_providers.dart';
import '../controllers/profile_editor_draft.dart';
import '../controllers/profile_media_picker.dart';
import 'profile_essential_fields.dart';
import 'profile_additional_fields.dart';

/// Editor dedicado; conserva el nombre público por compatibilidad con llamadores.
/// Posee y libera el borrador recibido. Solo publica datos después de persistir.
class ProfileEditSheet extends ConsumerStatefulWidget {
  const ProfileEditSheet({super.key, required this.draft});
  final ProfileEditorDraft draft;

  /// Usa navegación de página normal, sin hoja gigante ni modal anidado.
  static Future<bool?> show(BuildContext context, ProfileEditorDraft draft) =>
      Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => ProfileEditSheet(draft: draft)));

  @override
  ConsumerState<ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends ConsumerState<ProfileEditSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  bool _picking = false;
  String? _error;

  /// Libera controladores al retirar la ruta, también cuando se cancela con Atrás.
  @override
  void dispose() {
    widget.draft.dispose();
    super.dispose();
  }

  /// El selector solo cambia el borrador: la fotografía necesita Guardar igual que el nombre.
  Future<void> _pickAvatar() async {
    if (_saving || _picking) return;
    setState(() => _picking = true);
    try {
      final result = await ProfileMediaPicker.pickImage(context: context,
        title: 'avatar', hasExisting: widget.draft.photoPath?.isNotEmpty ?? false);
      if (mounted && result != null) {
        setState(() => widget.draft.photoPath = result.isEmpty ? null : result);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo seleccionar la foto.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Bloquea envíos repetidos y la salida mientras se confirma la persistencia.
  /// El correo editable es de contacto; no sustituye el correo de autenticación.
  Future<void> _save() async {
    if (_saving || _picking || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() { _saving = true; _error = null; });
    try {
      final session = ref.read(sessionGateProvider);
      if (!session.isAuthenticated || session.user.uid != widget.draft.ownerUid ||
          session.profile.uid != widget.draft.ownerUid) {
        setState(() {
          _saving = false;
          _error = 'La sesión cambió. Cierra esta página y vuelve a abrir tu perfil.';
        });
        return;
      }
      final current = session.profile;
      await ref.read(sessionGateProvider.notifier)
          .updateProfile(widget.draft.applyTo(current));
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se guardaron los cambios. Revisa la conexión e inténtalo de nuevo.';
        });
      }
    }
  }

  /// El formulario desplaza su contenido con el teclado y respeta fuente ampliada.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_picking,
    child: Scaffold(
      appBar: AppBar(title: const Text('Información personal')),
      body: SafeArea(child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, kNanoInitialDockHeight + 24),
          child: Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: _saving || _picking ? null : _pickAvatar,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(_picking ? 'Seleccionando foto…' : 'Cambiar o quitar foto'),
                ),
                const SizedBox(height: 16),
                AbsorbPointer(absorbing: _saving || _picking,
                  child: ProfileEssentialFields(
                    nameController: widget.draft.name,
                    usernameController: widget.draft.username,
                    emailController: widget.draft.email,
                    bioController: widget.draft.bio,
                    language: widget.draft.language,
                    onLanguageChanged: (value) =>
                      setState(() => widget.draft.language = value),
                  ),
                ),
                AbsorbPointer(absorbing: _saving || _picking,
                  child: ProfileAdditionalFields(draft: widget.draft)),
                if (_error != null) Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(liveRegion: true, child: Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error))),
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: _saving || _picking ? null : _save,
                  child: Text(_saving ? 'Guardando…' : 'Guardar cambios')),
                TextButton(onPressed: _saving || _picking ? null :
                  () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
              ],
            ),
          )),
        ),
      )),
    ),
  );
}