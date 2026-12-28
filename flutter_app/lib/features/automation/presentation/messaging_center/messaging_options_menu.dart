// messaging_options_menu.dart
//
// QUÉ HACE:
// Menú contextual limpio del Centro de Mensajería para acceder a Nano Negocio,
// Nano Tienda, Nano Personal, Canales/permisos e importación de copia `.crypt15`.
//
// CÓMO FUNCIONA:
// Agrupa las 5 acciones esenciales en 2 bloques claros y delega la apertura de Tienda
// a `NanoLibraryNavigation.open` para evitar conflictos de ramas en `go_router`.
//
// POR QUÉ EXISTE:
// Elimina duplicados del menú (`WhatsApp Web`, `Meta Cloud`, `Nano PC`) y evita esconder
// la acción principal de Difusión, que ahora vive en 1 toque en la cabecera (< 100L).

library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/nano_transitions.dart';
import '../../../../core/widgets/navigation/nano_library_navigation.dart';
import '../business/business_library_section_tabs.dart';
import '../business/nano_business_screen.dart';
import '../personal/nano_personal_screen.dart';
import 'whatsapp_backup_import_sheet.dart';

class MessagingOptionsMenu extends StatelessWidget {
  const MessagingOptionsMenu({super.key, this.onOpenChannels});

  final VoidCallback? onOpenChannels;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PopupMenuButton<String>(
      tooltip: 'Opciones de mensajería',
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: isDark ? const Color(0xF21E293B) : const Color(0xF8FFFFFF),
      surfaceTintColor: Colors.transparent,
      onSelected: (value) => _handleAction(context, value),
      itemBuilder: (_) => [
        _buildItem(
          'business',
          CupertinoIcons.briefcase,
          'Nano Negocio (Pedidos y Catálogo)',
        ),
        _buildItem('store', Icons.storefront_outlined, 'Nano Tienda'),
        _buildItem(
          'personal',
          CupertinoIcons.person_crop_circle,
          'Nano Personal',
        ),
        const PopupMenuDivider(),
        if (onOpenChannels != null)
          _buildItem('channels', Icons.shield_outlined, 'Canales y permisos'),
        _buildItem('backup', Icons.restore_rounded, 'Importar copia .crypt15'),
      ],
      icon: const Icon(Icons.tune_rounded, size: 20),
    );
  }

  /// Despacha la navegación limpia correspondiente a la opción elegida.
  void _handleAction(BuildContext context, String value) {
    switch (value) {
      case 'business':
        Navigator.of(context).push(
          nanoGlassPageRoute<void>(builder: (_) => const NanoBusinessScreen()),
        );
      case 'store':
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          NanoLibraryNavigation.open(
            router: router,
            section: BusinessLibrarySection.store,
          );
        }
      case 'personal':
        Navigator.of(context).push(
          nanoGlassPageRoute<void>(builder: (_) => const NanoPersonalScreen()),
        );
      case 'channels':
        onOpenChannels?.call();
      case 'backup':
        WhatsAppBackupImportSheet.show(context);
    }
  }

  PopupMenuItem<String> _buildItem(String val, IconData icon, String text) {
    return PopupMenuItem(
      value: val,
      child: Row(
        children: [
          Icon(icon, size: 19),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
