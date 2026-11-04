// messaging_options_menu.dart
// QUÉ HACE: Menú secundario flotante iOS para acciones complementarias del Centro de Mensajería.
// CÓMO FUNCIONA: Despliega PopupMenuButton estilizado con cristal iOS para Biblioteca, Web y Meta Cloud.
// POR QUÉ: Descongestiona la barra superior evitando sobrecarga de iconos (< 65 líneas).
library;

import 'package:flutter/material.dart';
import '../business/meta_inbox_screen.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import 'whatsapp_backup_import_sheet.dart';
import '../multimedia_composer/whatsapp_message_composer.dart';

class MessagingOptionsMenu extends StatelessWidget {
  const MessagingOptionsMenu({
    super.key,
    this.onOpenRemote,
    this.onOpenChannels,
  });

  final VoidCallback? onOpenRemote, onOpenChannels;

  @override
  /// Conserva acciones secundarias con botón compacto y área táctil completa.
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
        _buildItem('compose', Icons.send_rounded, 'Nuevo mensaje / difusión'),
        _buildItem('web', Icons.public_rounded, 'WhatsApp Web'),
        _buildItem('meta_cloud', Icons.cloud_outlined, 'Bandeja de Meta Cloud'),
        if (onOpenRemote != null)
          _buildItem('remote', Icons.devices_rounded, 'Nano PC'),
        if (onOpenChannels != null)
          _buildItem('channels', Icons.shield_outlined, 'Canales y permisos'),
        _buildItem('backup', Icons.restore_rounded, 'Importar copia .crypt15'),
      ],
      icon: const Icon(Icons.more_vert_rounded, size: 20),
    );
  }

  void _handleAction(BuildContext context, String value) {
    switch (value) {
      case 'compose':
        WhatsAppMessageComposer.show(context);
      case 'web':
        WhatsAppWebScreen.navigateTo(context);
      case 'meta_cloud':
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MetaInboxScreen()),
        );
      case 'remote':
        onOpenRemote?.call();
      case 'channels':
        onOpenChannels?.call();
      case 'backup':
        WhatsAppBackupImportSheet.show(context);
    }
  }

  /// Da al texto el ancho restante para que pueda ocupar varias líneas.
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
