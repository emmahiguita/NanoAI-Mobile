import 'package:flutter/cupertino.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../domain/auth_state.dart';
import 'account_action_groups.dart';
import 'profile_accordion.dart';
import 'profile_account_actions.dart';

/// Secciones agrupadas de la pantalla de perfil estilo GitHub Mobile / iOS Settings.
///
/// 1. Qué hace: Renderiza las secciones de navegación agrupada para Cuenta y Gobernanza de sesión.
/// 2. Para qué sirve: Mantiene el perfil ordenado, limpio y libre de formularios abiertos innecesarios.
/// 3. Cómo funciona: Dispone tarjetas Inset Grouped con Liquid Glass para «Cuenta y servicios» y «Sesión».
/// 4. Entradas y salidas: Recibe la sesión activa [session] y el estado de guardado [saving].
/// 5. Dependencias: [AccountActionGroups], [ProfileAccountActions], [ProfileSectionLabel].
/// 6. Estado modificado: Ninguno directo (delega en los componentes hijos).
/// 7. Errores controlados: Propaga flags deshabilitadas para prevenir doble interacción.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (cuerpo estructurado del perfil).
class ProfileFormSections extends StatelessWidget {
  final AuthState session;
  final bool saving;

  const ProfileFormSections({
    super.key,
    required this.session,
    required this.saving,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSectionLabel(label: 'Cuenta y servicios', colors: colors),
        AccountActionGroups(planTier: session.profile.planTier),
        ProfileSectionLabel(label: 'Sesión', colors: colors),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ProfileAccountActions(disabled: saving),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
