import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'nano_notification_stack.dart';

/// Construye avisos reales de permisos Android pendientes dentro de Ajustes.
///
/// Solo muestra tarjetas cuando existen permisos faltantes verificados por
/// [NanoRuntimeApi]; si todo está concedido o fueron descartados, no ocupa espacio.
class SettingsNoticesSection extends StatefulWidget {
  const SettingsNoticesSection({super.key});

  @override
  State<SettingsNoticesSection> createState() => _SettingsNoticesSectionState();
}

class _SettingsNoticesSectionState extends State<SettingsNoticesSection>
    with WidgetsBindingObserver {
  final Set<String> _dismissed = <String>{};
  Map<String, bool> _status = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final raw = await NanoRuntimeApi.instance.devicePermissionStatus();
      if (!mounted) return;
      setState(() {
        _status = {
          for (final entry in raw.entries)
            if (entry.key is String) entry.key as String: entry.value == true,
        };
      });
    } catch (_) {}
  }

  List<NanoNoticeItem> _buildItems() {
    if (_status.isEmpty) return const [];
    final runtime = NanoRuntimeApi.instance;
    final defs = <(String, String, String, IconData, Future<bool> Function())>[
      (
        'accessibility',
        'Accesibilidad pendiente',
        'Necesaria para acciones y automatización en pantalla.',
        CupertinoIcons.hand_draw,
        runtime.openAccessibilitySettings,
      ),
      (
        'notificationAccess',
        'Acceso a notificaciones',
        'Permite leer y responder mensajes entrantes de WhatsApp.',
        CupertinoIcons.bell,
        runtime.openNotificationAccessSettings,
      ),
      (
        'allFiles',
        'Acceso a archivos',
        'Requerido para explorar y enviar documentos locales.',
        CupertinoIcons.folder,
        runtime.openAllFilesAccessSettings,
      ),
      (
        'microphone',
        'Permiso de micrófono',
        'Necesario para dictado y transcripción de voz.',
        CupertinoIcons.mic,
        runtime.requestRuntimePermissions,
      ),
    ];

    return [
      for (final (key, title, subtitle, icon, action) in defs)
        if (_status[key] == false && !_dismissed.contains(key))
          NanoNoticeItem(
            id: key,
            title: title,
            subtitle: subtitle,
            icon: icon,
            isWarning: true,
            actionLabel: 'Activar',
            onAction: () async {
              await action();
              _refresh();
            },
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildItems();
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: NanoNotificationStack(
        items: items,
        onDismiss: (id) => setState(() => _dismissed.add(id)),
      ),
    );
  }
}
