part of 'whatsapp_integration_cards.dart';

/// QUÉ HACE: Construye las filas de estado factual de automatización en segundo
/// plano, reconociendo tanto modelos locales (`.litertlm`/`.gguf`/`.mnn`) como
/// motores externos activos (`Antigravity CLI agy`, `API Cloud` y `Servidor PC`).
Widget _buildBackgroundAutomationSettings({
  required BuildContext context,
  required WidgetRef ref,
  required Map<dynamic, dynamic> status,
  required bool sawWhatsAppNotification,
  required bool remoteInputReady,
  required Future<void> Function() onRefresh,
  required Future<void> Function(bool enabled) onSetEnabled,
  required Future<void> Function() onOpenListenerSettings,
  required Future<void> Function() onOpenOwnNotificationSettings,
  required Future<void> Function() onOpenBatteryExemption,
  Future<void> Function(bool enabled)? onSetAlwaysShowInPanel,
}) {
  final settings = ref.watch(settingsProvider);
  final engine = ref.watch(runtimeEngineProvider);
  final remoteCfg = ref.watch(remoteInferenceConfigProvider);

  final enabled = status['backgroundEnabled'] == true;
  final alwaysShowInPanel = status['alwaysShowInPanel'] != false;
  final listenerGranted = status['listenerGranted'] == true;
  final postNotificationsGranted = status['postNotificationsGranted'] != false;
  final batteryIgnored = status['batteryIgnored'] == true;
  final runtimeRunning = status['runtimeRunning'] == true;
  final pending = (status['pendingCount'] as num?)?.toInt() ?? 0;

  final isRemoteActive = remoteCfg.isRemote &&
      settings.automationModelMode != AutomationModelMode.deterministicOnly;

  final selectedModelPath = isRemoteActive
      ? remoteCfg.virtualModelPath
      : switch (settings.automationModelMode) {
          AutomationModelMode.sameAsChat => settings.chatModelPath,
          AutomationModelMode.specificModel => settings.automationModelPath,
          AutomationModelMode.deterministicOnly => '',
        };
  final selectedModelName = isRemoteActive
      ? remoteCfg.targetLabel
      : switch (settings.automationModelMode) {
          AutomationModelMode.sameAsChat =>
            settings.chatModelId.isNotEmpty
                ? settings.chatModelId
                : (selectedModelPath.isNotEmpty
                      ? selectedModelPath.split(Platform.pathSeparator).last
                      : ''),
          AutomationModelMode.specificModel =>
            settings.automationModelId.isNotEmpty
                ? settings.automationModelId
                : (selectedModelPath.isNotEmpty
                      ? selectedModelPath.split(Platform.pathSeparator).last
                      : ''),
          AutomationModelMode.deterministicOnly => 'Determinista (0 LLM)',
        };
  final modelSelected = isRemoteActive ||
      (selectedModelPath.trim().isNotEmpty &&
          File(selectedModelPath).existsSync());
  final runtimeReady = isRemoteActive ||
      (engine.phase == EnginePhase.ready &&
          modelSelected &&
          engine.modelPath == selectedModelPath);
  final backgroundReady =
      enabled && listenerGranted && batteryIgnored && postNotificationsGranted;

  return SettingsCard(
    children: [
      SettingsRow(
        icon: modelSelected
            ? Icons.check_circle_outline_rounded
            : Icons.error_outline_rounded,
        title: '1. Motor / Modelo para responder',
        subtitle: modelSelected
            ? '$selectedModelName · Activo para UI y segundo plano (toca para cambiar Local/API)'
            : settings.automationModelMode ==
                  AutomationModelMode.deterministicOnly
            ? 'Modo determinista (IA apagada): toca para activar Local o API'
            : 'Toca para elegir Modelo Local, Antigravity CLI (agy) o API Cloud',
        trailing: ValueBadge(label: modelSelected ? 'LISTO' : 'ELEGIR'),
        onTap: () =>
            AutomationSettingsPickers.pickAutomationModelMode(context, ref),
        showChevron: true,
      ),
      SettingsRow(
        icon: runtimeReady ? Icons.memory_rounded : Icons.memory_outlined,
        title: '2. Estado del motor',
        subtitle: isRemoteActive
            ? '${remoteCfg.targetLabel} conectado y listo (0 MB RAM local)'
            : runtimeReady
            ? 'Modelo local cargado y health check correcto'
            : modelSelected
            ? 'En reposo; se inicia automáticamente al redactar'
            : 'Selecciona un modelo local o activa API / Antigravity CLI',
        trailing: ValueBadge(
          label: runtimeReady
              ? 'LISTO'
              : engine.phase == EnginePhase.starting
              ? 'INICIANDO'
              : 'EN ESPERA',
        ),
        showChevron: false,
      ),
      SettingsRow(
        icon: backgroundReady
            ? Icons.cloud_done_outlined
            : Icons.cloud_off_outlined,
        title: '3. Capacidad en segundo plano',
        subtitle: backgroundReady
            ? 'Runtime, avisos propios, listener y batería habilitados'
            : 'Activa runtime, avisos propios, listener y exención de batería',
        trailing: ValueBadge(label: backgroundReady ? 'LISTO' : 'FALTA'),
        showChevron: false,
      ),
      SettingsRow(
        icon: remoteInputReady ? Icons.reply_all_rounded : Icons.reply_outlined,
        title: '4. Respuesta RemoteInput',
        subtitle: remoteInputReady
            ? 'Android expone una acción de respuesta compatible'
            : sawWhatsAppNotification
            ? 'La notificación activa no permite respuesta directa'
            : 'Pendiente de observar una notificación de WhatsApp',
        trailing: ValueBadge(
          label: remoteInputReady
              ? 'LISTO'
              : sawWhatsAppNotification
              ? 'NO'
              : 'PENDIENTE',
        ),
        onTap: onRefresh,
        showChevron: false,
      ),
      SettingsRow(
        icon: enabled ? Icons.phonelink_erase : Icons.phone_android,
        title: 'Procesar en segundo plano',
        subtitle: enabled
            ? 'Responder con Nano cerrada y pantalla apagada'
            : 'Solo con Nano abierta',
        trailing: Switch(value: enabled, onChanged: onSetEnabled),
        showChevron: false,
      ),
      SettingsRow(
        icon: Icons.notification_important_outlined,
        title: 'Mostrar siempre en el panel',
        subtitle: alwaysShowInPanel
            ? 'Notificación interactiva con icono Nano siempre visible'
            : 'Solo en segundo plano o con borradores pendientes',
        trailing: Switch(
          value: alwaysShowInPanel,
          onChanged: onSetAlwaysShowInPanel,
        ),
        showChevron: false,
      ),
      SettingsRow(
        icon: Icons.mark_chat_unread_outlined,
        title: 'Notificaciones propias de Nano',
        subtitle: postNotificationsGranted
            ? 'Activas — avisos de reglas, borradores y confirmaciones'
            : 'Bloqueadas en Android — toca para activarlas',
        trailing: ValueBadge(label: postNotificationsGranted ? 'SÍ' : 'FALTA'),
        onTap: onOpenOwnNotificationSettings,
        showChevron: false,
      ),
      SettingsRow(
        icon: Icons.notifications_active_outlined,
        title: 'Acceso a notificaciones',
        subtitle: listenerGranted
            ? 'Concedido — Nano ve los mensajes entrantes'
            : 'Necesario para ver los mensajes entrantes',
        trailing: ValueBadge(label: listenerGranted ? 'SÍ' : 'FALTA'),
        onTap: onOpenListenerSettings,
        showChevron: false,
      ),
      SettingsRow(
        icon: Icons.battery_std,
        title: 'Exención de batería',
        subtitle: batteryIgnored
            ? 'Concedida — el sistema permite trabajar en segundo plano'
            : 'Android bloquea el arranque sin ella: toca para concederla',
        trailing: ValueBadge(label: batteryIgnored ? 'SÍ' : 'FALTA'),
        onTap: onOpenBatteryExemption,
        showChevron: false,
      ),
      SettingsRow(
        icon: Icons.inbox_outlined,
        title: runtimeRunning ? 'Procesando ahora' : 'En reposo',
        subtitle: pending == 0
            ? 'Sin mensajes en cola'
            : '$pending mensaje(s) en cola',
        trailing: ValueBadge(label: runtimeRunning ? 'ACTIVO' : 'IDLE'),
        onTap: onRefresh,
        showChevron: false,
      ),
    ],
  );
}
