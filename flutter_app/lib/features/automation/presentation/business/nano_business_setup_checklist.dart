// nano_business_setup_checklist.dart
//
// QUÉ HACE:
// Muestra una guía visual de arranque (`X/4 listo para vender`) para cualquier comerciante
// en la pestaña Negocio de Nano Negocios.
//
// CÓMO FUNCIONA:
// Evalúa 4 requisitos reales sobre [BusinessFacts]: identidad (nombre y horario),
// catálogo con productos, medios de pago configurados y atención/canales listos.
// Cada paso pendiente lleva en 1 toque a la pestaña o diálogo correspondiente.
//
// POR QUÉ EXISTE:
// Permite que una persona no técnica organice su negocio al 100% sin perderse entre pestañas.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/business/business_facts.dart';
import '../../engine/messaging/messaging_package.dart';
import '../widgets/settings_row.dart';
import 'nano_business_sections.dart';

class NanoBusinessSetupChecklist extends ConsumerWidget {
  final BusinessFacts facts;
  final VoidCallback onEditIdentity;
  final VoidCallback onEditPayments;

  const NanoBusinessSetupChecklist({
    super.key,
    required this.facts,
    required this.onEditIdentity,
    required this.onEditPayments,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.watch(ruleRegistryProvider);
    final hasIdentity =
        facts.businessName.trim().isNotEmpty && facts.hours.trim().isNotEmpty;
    final hasProducts = facts.products.any((p) => p.isAvailable);
    final hasPayments = facts.payments.trim().isNotEmpty;
    final hasChannel =
        MessagingPackage.known.any(registry.isChannelRuleActive) ||
        facts.profile.autoReply;

    final doneCount = [
      hasIdentity,
      hasProducts,
      hasPayments,
      hasChannel,
    ].where((ok) => ok).length;

    if (doneCount == 4) {
      final cs = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => DefaultTabController.maybeOf(context)?.animateTo(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.checkmark_seal_fill,
                    size: 16,
                    color: Color(0xFF22C55E),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Negocio listo para atender y vender (4/4)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 14,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final tabs = DefaultTabController.maybeOf(context);
    return NanoBusinessSection(
      'Guía rápida ($doneCount/4 listo para vender)',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: doneCount / 4,
              minHeight: 6,
            ),
          ),
        ),
        if (!hasIdentity)
          SettingsRow(
            icon: CupertinoIcons.building_2_fill,
            title: '1. Define nombre y horario',
            subtitle: 'Toca aquí para completar los datos básicos de tu negocio.',
            onTap: onEditIdentity,
          ),
        if (!hasProducts)
          SettingsRow(
            icon: CupertinoIcons.cube_box,
            title: '2. Agrega tu primer producto',
            subtitle: 'Incluye precio, stock y cómo funciona para que Nano venda.',
            onTap: () => tabs?.animateTo(1),
          ),
        if (!hasPayments)
          SettingsRow(
            icon: CupertinoIcons.creditcard,
            title: '3. Configura tus medios de pago',
            subtitle: 'Transferencia, tarjeta, billetera digital o efectivo.',
            onTap: onEditPayments,
          ),
        if (!hasChannel)
          SettingsRow(
            icon: CupertinoIcons.chat_bubble_2,
            title: '4. Conecta un canal de mensajería',
            subtitle: 'Enciende WhatsApp, WhatsApp Business o Telegram en Canales.',
            onTap: () => tabs?.animateTo(4),
          ),
      ],
    );
  }
}
