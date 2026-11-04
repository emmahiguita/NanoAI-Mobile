import 'package:flutter/material.dart';
import '../screens/account_detail_screen.dart';

/// Compatibilidad para accesos antiguos: ya no acepta identidades Google manuales.
class GoogleAccountDialog extends StatelessWidget {
  const GoogleAccountDialog({super.key});

  /// Abre el detalle de la sesión real como página, sin un diálogo de vinculación falsa.
  static Future<void> show(BuildContext context) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => const AccountDetailScreen(detail: AccountDetail.google)));
  }

  /// Los consumidores que aún construyan el widget reciben el mismo detalle seguro.
  @override
  Widget build(BuildContext context) =>
      const AccountDetailScreen(detail: AccountDetail.google);
}