import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/messaging/messaging_package.dart';
import '../../engine/scheduling/rule_registry.dart';
import '../messaging_center/messaging_center_providers.dart';
import '../widgets/settings_row.dart';
import 'meta_business_lines_screen.dart';
import 'nano_business_sections.dart';

/// Muestra las conexiones por canal separando la regla del acceso al teléfono.
class NanoBusinessChannelsTab extends ConsumerStatefulWidget {
  const NanoBusinessChannelsTab({super.key});

  @override
  ConsumerState<NanoBusinessChannelsTab> createState() => _ChannelsState();
}

class _ChannelsState extends ConsumerState<NanoBusinessChannelsTab> {
  static const _package = MessagingPackage.whatsappBusiness;
  bool _changingRule = false;
  bool _ruleReady = false;
  late final AppLifecycleListener _lifecycle;

  /// Relee la conexión al volver de la configuración de Android.
  @override
  void initState() {
    super.initState();
    _loadRules();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (mounted && Platform.isAndroid) {
          ref.invalidate(notificationAccessProvider);
        }
      },
    );
  }

  /// Espera el registro para evitar mostrar una regla guardada como pausada.
  Future<void> _loadRules() async {
    try {
      await ref.read(ruleRegistryProvider).load();
      if (mounted) setState(() => _ruleReady = true);
    } catch (_) {
      if (mounted) {
        showBusinessNotice(
          context,
          'No se pudieron leer las reglas de mensajería.',
        );
      }
    }
  }

  /// Suelta el observador al cerrar la pantalla.
  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Conserva la regla existente al pausarla y espera el guardado del registro.
  Future<void> _changeRule(bool enabled) async {
    if (_changingRule) return;
    final registry = ref.read(ruleRegistryProvider);
    setState(() => _changingRule = true);
    try {
      await registry.load();
      if (!mounted) return;
      const id = RuleRegistry.universalWhatsAppBusinessRuleId;
      if (registry.rules.any((rule) => rule.id == id)) {
        registry.setEnabled(id, enabled);
      } else if (enabled) {
        registry.seedWhatsAppRule(_package);
      }
      await registry.flush();
    } catch (_) {
      if (mounted) {
        showBusinessNotice(
          context,
          'No se pudo guardar la regla de WhatsApp Business.',
        );
      }
    } finally {
      if (mounted) setState(() => _changingRule = false);
    }
  }

  /// Enlaza con Mensajería y Meta desde el mismo lugar en cualquier pantalla.
  @override
  Widget build(BuildContext context) {
    final registry = ref.watch(ruleRegistryProvider);
    final active = registry.isWhatsAppRuleActive(_package);
    final access = Platform.isAndroid
        ? ref.watch(notificationAccessProvider)
        : null;
    final connection = access?.valueOrNull;
    final status = switch (connection) {
      _ when !Platform.isAndroid =>
        'El canal por notificaciones está disponible en Android.',
      _ when access?.isLoading == true =>
        'Comprobando el permiso de notificaciones…',
      null => 'No se pudo comprobar el acceso a las notificaciones.',
      _ when !connection.accessGranted =>
        'Falta el permiso de acceso a las notificaciones.',
      _ when !connection.connected =>
        'Permiso concedido. El servicio está desconectado.',
      _ => 'Servicio de notificaciones conectado.',
    };
    return NanoBusinessList(
      children: [
        NanoBusinessSection(
          'Mensajería en el dispositivo',
          children: [
            SettingsRow(
              icon: CupertinoIcons.briefcase,
              title: 'WhatsApp Business',
              subtitle: [
                if (Platform.isAndroid && _ruleReady)
                  active ? 'Regla activada.' : 'Regla pausada.',
                status,
                if (!registry.persistenceHealthy)
                  'El registro no confirmó el guardado de las reglas.',
              ].join(' '),
              showChevron: false,
              trailing: Semantics(
                label: 'Regla comercial de WhatsApp Business',
                child: Switch.adaptive(
                  value: active,
                  onChanged: !Platform.isAndroid || _changingRule || !_ruleReady
                      ? null
                      : _changeRule,
                ),
              ),
            ),
            if (Platform.isAndroid && connection?.connected != true)
              SettingsRow(
                icon: CupertinoIcons.bell,
                title: 'Administrar permisos',
                subtitle:
                    'Abre Mensajería para revisar el acceso del dispositivo.',
                onTap: () => context.push('/automation/messages'),
              ),
            SettingsRow(
              icon: CupertinoIcons.chat_bubble_2,
              title: 'WhatsApp Personal',
              subtitle:
                  'Asigna cada conversación al agente comercial desde Mensajería.',
              onTap: () => context.push('/automation/messages'),
            ),
          ],
        ),
        NanoBusinessSection(
          'Plataforma de Meta',
          children: [
            SettingsRow(
              icon: CupertinoIcons.cloud,
              title: 'Líneas y plantillas de WhatsApp',
              subtitle:
                  'Administra la conexión, la bandeja y las plantillas de cada línea.',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MetaBusinessLinesScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
