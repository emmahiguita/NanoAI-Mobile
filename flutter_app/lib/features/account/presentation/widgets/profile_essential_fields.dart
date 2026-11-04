import 'package:flutter/cupertino.dart';
import 'nano_glass_field.dart';
import 'profile_choice_field.dart';

/// QUÉ HACE:
/// Campos esenciales y depurados de identidad para el perfil de usuario.
///
/// CÓMO FUNCIONA:
/// Presenta los campos estrictamente relevantes (nombre, usuario, correo, idioma y bio)
/// con iconografía Cupertino limpia y estilizada.
///
/// POR QUÉ:
/// Elimina los iconos coloridos y pesados, ofreciendo una experiencia tipográfica sobria.
class ProfileEssentialFields extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController usernameController;
  final TextEditingController emailController;
  final TextEditingController bioController;
  final String language;
  final ValueChanged<String> onLanguageChanged;

  const ProfileEssentialFields({
    super.key,
    required this.nameController,
    required this.usernameController,
    required this.emailController,
    required this.bioController,
    required this.language,
    required this.onLanguageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoGlassField(
          controller: nameController,
          label: 'Nombre completo',
          hint: 'Tu nombre',
          prefixIcon: CupertinoIcons.person,
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Escribe tu nombre.' : null,
        ),
        const SizedBox(height: 12),
        NanoGlassField(
          controller: usernameController,
          label: 'Nombre de usuario',
          hint: '@usuario',
          prefixIcon: CupertinoIcons.at,
        ),
        const SizedBox(height: 12),
        NanoGlassField(
          controller: emailController,
          label: 'Correo de contacto',
          helperText: 'No cambia el correo con el que inicias sesión.',
          hint: 'nombre@correo.com',
          prefixIcon: CupertinoIcons.mail,
          keyboardType: TextInputType.emailAddress,
          validator: (value) {
            final email = (value ?? '').trim();
            return email.isEmpty ||
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                ? null
                : 'Revisa el formato del correo.';
          },
        ),
        const SizedBox(height: 8),
        ProfileChoiceField(
          label: 'Idioma preferido',
          value: language,
          icon: CupertinoIcons.globe,
          options: const [
            'Español',
            'English',
            'Português',
            'Français',
            'Deutsch',
            'Italiano',
          ],
          onChanged: onLanguageChanged,
        ),
        const SizedBox(height: 8),
        NanoGlassField(
          controller: bioController,
          label: 'Sobre mí',
          hint: 'Breve descripción o presentación.',
          prefixIcon: CupertinoIcons.pencil,
          keyboardType: TextInputType.multiline,
          minLines: 2,
          maxLines: 4,
          textInputAction: TextInputAction.newline,
        ),
      ],
    );
  }
}
