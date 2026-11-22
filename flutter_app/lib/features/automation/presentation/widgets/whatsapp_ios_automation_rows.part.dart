part of 'whatsapp_integration_cards.dart';

/// Filas de estado factual en iOS: WhatsApp Web integrado, Share/URL y avisos locales.
List<Widget> _buildIosBackgroundAutomationRows({
  required BuildContext context,
  required bool postNotificationsGranted,
  required bool runtimeRunning,
  required int pending,
  required Future<void> Function() onRefresh,
  required Future<void> Function() onOpenOwnNotificationSettings,
}) {
  final webConnected = whatsAppWebBridgeController.currentSession.isConnected;
  return [
    SettingsRow(
      icon: webConnected ? Icons.public_rounded : Icons.qr_code_scanner_rounded,
      title: '3. Puente WhatsApp Web (iOS)',
      subtitle: webConnected
          ? 'Vinculado — lectura y respuesta directa dentro de Nano'
          : 'Toca para vincular WhatsApp Web (alternativa al listener Android)',
      trailing: ValueBadge(label: webConnected ? 'LISTO' : 'VINCULAR'),
      onTap: () async {
        await WhatsAppWebScreen.navigateTo(context);
        await onRefresh();
      },
      showChevron: true,
    ),
    const SettingsRow(
      icon: Icons.send_to_mobile_rounded,
      title: '4. Despacho nativo iOS',
      subtitle:
          'Envío directo por WhatsApp Web, esquema whatsapp:// y ShareSheet',
      trailing: ValueBadge(label: 'ACTIVO'),
      showChevron: false,
    ),
    SettingsRow(
      icon: Icons.bolt_rounded,
      title: '5. Atajos de iOS (Siri)',
      subtitle:
          'Dispara el atajo "NanoWhatsApp" (shortcuts://) para envío nativo',
      trailing: const ValueBadge(label: 'CONFIG'),
      onTap: () => _configureIosShortcutDialog(context),
      showChevron: true,
    ),
    SettingsRow(
      icon: Icons.mark_chat_unread_outlined,
      title: 'Notificaciones propias de Nano',
      subtitle: postNotificationsGranted
          ? 'Activas — avisos de borradores y recordatorios en iOS'
          : 'Desactivadas en Ajustes — toca para habilitarlas',
      trailing: ValueBadge(label: postNotificationsGranted ? 'SÍ' : 'FALTA'),
      onTap: onOpenOwnNotificationSettings,
      showChevron: false,
    ),
    SettingsRow(
      icon: Icons.inbox_outlined,
      title: runtimeRunning ? 'Procesando ahora' : 'En reposo',
      subtitle: pending == 0
          ? 'Sin mensajes en cola'
          : '$pending mensaje(s) en cola',
      trailing: ValueBadge(label: runtimeRunning ? 'ACTIVO' : 'REPOSO'),
      onTap: onRefresh,
      showChevron: false,
    ),
  ];
}

/// Resuelve ruta y etiqueta visible del modelo/motor de automatización activo.
({String path, String name, bool selected}) _resolveAutomationModelInfo(
  dynamic settings,
  RemoteInferenceConfig remoteCfg,
  bool isRemoteActive,
) {
  final mode = settings.automationModelMode as AutomationModelMode;
  final path = isRemoteActive
      ? remoteCfg.virtualModelPath
      : switch (mode) {
          AutomationModelMode.sameAsChat => settings.chatModelPath as String,
          AutomationModelMode.specificModel =>
            settings.automationModelPath as String,
          AutomationModelMode.deterministicOnly => '',
        };
  final name = isRemoteActive
      ? remoteCfg.targetLabel
      : switch (mode) {
          AutomationModelMode.sameAsChat =>
            (settings.chatModelId as String).isNotEmpty
                ? settings.chatModelId as String
                : (path.isNotEmpty ? path.split(Platform.pathSeparator).last : ''),
          AutomationModelMode.specificModel =>
            (settings.automationModelId as String).isNotEmpty
                ? settings.automationModelId as String
                : (path.isNotEmpty ? path.split(Platform.pathSeparator).last : ''),
          AutomationModelMode.deterministicOnly => 'Determinista (0 LLM)',
        };
  final selected = isRemoteActive ||
      (path.trim().isNotEmpty && File(path).existsSync());
  return (path: path, name: name, selected: selected);
}

Future<void> _configureIosShortcutDialog(BuildContext context) async {
  const bridge = IosShortcutsBridge();
  final current = await bridge.getWhatsAppShortcutName();
  if (!context.mounted) return;
  final controller = TextEditingController(text: current);
  final saved = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Atajo de iOS (Siri)'),
      content: TextField(
        controller: controller,
        decoration: const InputDecoration(
          labelText: 'Nombre del atajo en Apple Shortcuts',
          hintText: IosShortcutsBridge.defaultWhatsAppShortcut,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (saved != null) await bridge.setWhatsAppShortcutName(saved);
}
