import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../nano_profile_helpers.dart';
import 'nano_profile_text_field.dart';

/// QUÉ HACE:
/// Organiza los campos agrupados del editor de perfil (Identidad, Presentación y Contacto).
///
/// CÓMO FUNCIONA:
/// - Agrupa pares de campos cortos mediante `_pair` cuando el ancho disponible supera
///   `520dp` (modo horizontal o pantallas anchas), reduciendo a la mitad la altura
///   vertical requerida con el teclado abierto.
/// - Reserva el contador de caracteres únicamente para `Biografía`.
///
/// POR QUÉ:
/// Elimina duplicación de ramas wide/narrow (DRY), mantiene el archivo bajo 199 líneas
/// y ofrece una experiencia fluida en modo horizontal.
class NanoProfileEditFields extends StatelessWidget {
  const NanoProfileEditFields({
    super.key,
    required this.name,
    required this.user,
    required this.role,
    required this.status,
    required this.bio,
    required this.skills,
    required this.location,
    required this.website,
    required this.email,
    required this.initialFocusBio,
    required this.onChanged,
  });

  final TextEditingController name, user, role, status;
  final TextEditingController bio, skills, location, website, email;
  final bool initialFocusBio;
  final VoidCallback onChanged;

  /// Renderiza el subtítulo de cada sección del formulario.
  Widget _groupTitle(NanoColors colors, String text) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 10),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: colors.onSurfaceVariant,
      ),
    ),
  );

  /// Acomoda dos campos lado a lado cuando [wide] es `true`, o uno debajo del otro.
  Widget _pair(bool wide, Widget left, Widget right) => wide
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [left, right],
        );

  /// Construye los grupos de campos adaptando pares en pantallas anchas u horizontales.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 520;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _groupTitle(colors, 'Identidad'),
            _pair(
              wide,
              NanoProfileTextField(
                controller: name,
                label: 'Nombre',
                maxLength: 60,
                onChanged: onChanged,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Escribe tu nombre'
                    : null,
              ),
              NanoProfileTextField(
                controller: user,
                label: 'Usuario',
                prefix: '@',
                maxLength: 30,
                onChanged: onChanged,
                validator: nanoValidateUsername,
              ),
            ),
            _pair(
              wide,
              NanoProfileTextField(
                controller: role,
                label: 'Rol',
                hint: 'Especialidad o cargo',
                maxLength: 40,
                onChanged: onChanged,
              ),
              NanoProfileTextField(
                controller: status,
                label: 'Estado',
                hint: 'Disponible para proyectos',
                maxLength: 45,
                onChanged: onChanged,
              ),
            ),
            _groupTitle(colors, 'Presentación'),
            NanoProfileTextField(
              controller: bio,
              label: 'Biografía',
              maxLength: 160,
              maxLines: wide ? 2 : 3,
              showCounter: true,
              autofocus: initialFocusBio,
              onChanged: onChanged,
            ),
            NanoProfileTextField(
              controller: skills,
              label: 'Habilidades',
              hint: 'IA, Flutter, Automatización',
              maxLength: 120,
              onChanged: onChanged,
            ),
            _groupTitle(colors, 'Contacto'),
            _pair(
              wide,
              NanoProfileTextField(
                controller: location,
                label: 'Ubicación',
                hint: 'Ciudad, País',
                maxLength: 70,
                onChanged: onChanged,
              ),
              NanoProfileTextField(
                controller: website,
                label: 'Sitio web',
                hint: 'https://tu-sitio.com',
                maxLength: 180,
                keyboard: TextInputType.url,
                onChanged: onChanged,
                validator: (v) =>
                    (v != null &&
                        v.trim().isNotEmpty &&
                        nanoValidateUrl(v) == null)
                    ? 'Introduce un dominio válido'
                    : null,
              ),
            ),
            NanoProfileTextField(
              controller: email,
              label: 'Correo público',
              hint: 'contacto@dominio.com',
              maxLength: 100,
              keyboard: TextInputType.emailAddress,
              action: TextInputAction.done,
              onChanged: onChanged,
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.isEmpty) return null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)
                    ? null
                    : 'Introduce un correo válido';
              },
            ),
          ],
        );
      },
    );
  }
}
