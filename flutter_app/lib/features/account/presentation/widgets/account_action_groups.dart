import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../screens/account_detail_screen.dart';
import 'nano_account_section.dart';
import 'nano_account_tile.dart';

/// QUÉ HACE:
/// Renderiza el grupo de acciones de cuenta en el pie de `Mi perfil` (Mi cuenta,
/// Mi plan y Ayuda y soporte).
///
/// CÓMO FUNCIONA:
/// - Agrupa filas `NanoAccountTile` dentro de `NanoAccountSection`.
/// - Navega a subpantallas de cuenta (`AccountDetailScreen`) o a `/account/subscription`.
/// - Omite la fila redundante `Ajustes` (`context.push('/settings')`), ya que `/settings`
///   es una rama raíz de `StatefulShellRoute` en el dock inferior y empujarla sobre
///   el stack standalone `/account` duplicaba la clave global del branch navigator.
///
/// POR QUÉ:
/// Elimina el error de componente al pulsar `Ajustes` dentro de `Mi perfil`, evita
/// navegación circular (`Ajustes -> Mi perfil -> Ajustes`) y cumple el principio KISS.
class AccountActionGroups extends ConsumerWidget {
  const AccountActionGroups({
    super.key,
    required this.planTier,
  });

  /// Nivel de plan activo del usuario (`free`, `pro`, `business`).
  final String planTier;

  /// Abre una subpantalla de detalle (`AccountDetailScreen`) en la pila de navegación actual.
  void _open(BuildContext context, AccountDetail detail) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountDetailScreen(detail: detail),
      ),
    );
  }

  /// Traduce el identificador interno del plan a una etiqueta legible en español.
  String _planLabel(String tier) => switch (tier.toLowerCase()) {
    'pro' => 'Pro',
    'business' => 'Business',
    _ => 'Gratuito',
  };

  /// Construye la lista de opciones de cuenta sin duplicar la pestaña de Ajustes.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    return NanoAccountSection(
      children: [
        NanoAccountTile(
          icon: CupertinoIcons.person_crop_circle,
          title: 'Mi cuenta',
          onTap: () => _open(context, AccountDetail.account),
        ),
        NanoAccountTile(
          icon: CupertinoIcons.sparkles,
          title: 'Mi plan',
          trailing: Text(
            _planLabel(planTier),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
          ),
          onTap: () => context.push('/account/subscription'),
        ),
        NanoAccountTile(
          icon: CupertinoIcons.question_circle,
          title: 'Ayuda y soporte',
          onTap: () => _open(context, AccountDetail.help),
        ),
      ],
    );
  }
}
