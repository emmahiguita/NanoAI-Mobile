import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/messaging_platform.dart';
import 'messaging_apps_bar.dart';
import 'messaging_center_providers.dart';
import 'messaging_connection_controls.dart';

/// Agrupa los filtros de cuenta y las conexiones debajo de los filtros de chats.
class MessagingAccountsSection extends ConsumerWidget {
  const MessagingAccountsSection({super.key});

  /// Muestra la cuenta activa incluso cuando los controles est?n plegados.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(selectedPlatformFilterProvider);
    final account = switch (platform) {
      MessagingPlatform.whatsapp => 'Personal',
      MessagingPlatform.whatsappBusiness => 'Negocio',
      _ => platform?.label,
    };

    return ExpansionTile(
      key: const PageStorageKey('messaging-accounts'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedAlignment: Alignment.centerLeft,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      collapsedShape: const Border(),
      dense: true,
      title: const Text('Cuentas y conexiones'),
      subtitle: account == null ? null : Text('Filtro activo: $account'),
      children: const [MessagingAppsBar(), MessagingConnectionControls()],
    );
  }
}
