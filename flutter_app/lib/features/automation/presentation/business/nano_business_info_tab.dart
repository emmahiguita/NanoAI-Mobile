// nano_business_info_tab.dart
//
// QUÉ HACE:
// Presenta la vista principal de la pestaña Negocio: guía rápida de arranque,
// resumen de caja/inventario del día y datos operativos de sede, horario y entregas.
//
// CÓMO FUNCIONA:
// Observa `businessFactsNotifierProvider` y `CommercialOrderStore.revision` para reflejar
// cambios en vivo y abrir editores o saltar a la pestaña correspondiente en 1 toque.
//
// POR QUÉ EXISTE:
// Ofrece al comerciante un panel simple, entendible y accionable desde el primer segundo.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/checkout/commercial_order_store.dart';
import '../../engine/messaging/tone_profile_providers.dart';
import '../widgets/dialogs/business_name_edit_dialog.dart';
import '../widgets/dialogs/delivery_edit_dialog.dart';
import '../widgets/dialogs/hours_edit_dialog.dart';
import '../widgets/dialogs/location_edit_dialog.dart';
import '../widgets/dialogs/payment_methods_dialog.dart';
import '../widgets/settings_row.dart';
import 'nano_business_backup_section.dart';
import 'nano_business_kpi_tile.dart';
import 'nano_business_order_actions.dart';
import 'nano_business_payments_tab.dart';
import 'nano_business_sections.dart';
import 'nano_business_setup_checklist.dart';
import 'nano_business_simulator_dialog.dart';

/// Datos que el agente consulta para identificar el negocio y atender pedidos.
class NanoBusinessInfoTab extends ConsumerWidget {
  const NanoBusinessInfoTab({super.key});

  /// Presenta los datos guardados con iconografía limpia sin fondo y lleva cada fila a su editor.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = ref.watch(businessFactsNotifierProvider);
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    final outOfStock = facts.products.where((p) => !p.isAvailable || p.stock == 0).length;
    final lowStock = facts.products
        .where((p) => p.isAvailable && !p.treatsAsService && p.stock != null && p.stock! > 0 && p.stock! <= 3)
        .length;
    return NanoBusinessList(
      children: [
        NanoBusinessSetupChecklist(
          facts: facts,
          onEditIdentity: () => editBusinessValue<String>(
            context,
            editor: (_) => facts.businessName.trim().isEmpty
                ? BusinessNameEditDialog(initial: facts.businessName)
                : HoursEditDialog(initial: facts.hours),
            save: facts.businessName.trim().isEmpty
                ? notifier.setBusinessName
                : notifier.setHours,
          ),
          onEditPayments: () => editBusinessValue<String>(
            context,
            editor: (_) => PaymentMethodsDialog(initial: facts.payments),
            save: notifier.setPayments,
          ),
        ),
        ValueListenableBuilder<int>(
          valueListenable: CommercialOrderStore.revision,
          builder: (context, _, _) {
            final s = CommercialOrderStore.summary();
            final tabs = DefaultTabController.maybeOf(context);
            final cs = Theme.of(context).colorScheme;
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: NanoBusinessKpiTile(
                            icon: CupertinoIcons.money_dollar_circle,
                            label: 'Caja de hoy',
                            value: '\$${formatCommercialMoney(s.todayPaid)}',
                            subtitle: s.pendingCount > 0
                                ? '${s.pendingCount} por cobrar (\$${formatCommercialMoney(s.pendingTotal)})'
                                : 'Mes: \$${formatCommercialMoney(s.monthPaid)}',
                            color: const Color(0xFF22C55E),
                            onTap: () => tabs?.animateTo(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: NanoBusinessKpiTile(
                            icon: CupertinoIcons.cube_box,
                            label: 'Catálogo activo',
                            value: outOfStock > 0
                                ? '${facts.products.length - outOfStock}/${facts.products.length} ítems'
                                : '${facts.products.length} ítems',
                            subtitle: outOfStock > 0
                                ? '$outOfStock agotado(s) o pausado(s)'
                                : lowStock > 0
                                ? '$lowStock con stock bajo (≤3)'
                                : 'Todo disponible',
                            color: (outOfStock > 0 || lowStock > 0)
                                ? const Color(0xFFF59E0B)
                                : cs.primary,
                            onTap: () => tabs?.animateTo(1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onPressed: () => NanoBusinessSimulatorDialog.show(
                      context,
                      facts,
                      ref.read(businessToneProfileNotifierProvider),
                    ),
                    icon: const Icon(CupertinoIcons.sparkles, size: 17),
                    label: const Text('Probar vendedor IA', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            );
          },
        ),
        NanoBusinessSection(
          'Sede y operación',
          children: [
            SettingsRow(
              icon: CupertinoIcons.bag,
              title: 'Nombre comercial',
              subtitle: _value(facts.businessName, 'Añade el nombre que verán tus clientes.'),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => BusinessNameEditDialog(initial: facts.businessName),
                save: notifier.setBusinessName,
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.location,
              title: 'Ubicación y modalidad',
              subtitle: _value(facts.location, 'Indica la sede o cómo atiendes en línea.'),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => LocationEditDialog(initial: facts.location),
                save: notifier.setLocation,
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.clock,
              title: 'Horario de atención',
              subtitle: _value(facts.hours, 'Añade días, horas y excepciones de atención.'),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => HoursEditDialog(initial: facts.hours),
                save: notifier.setHours,
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.cube_box,
              title: 'Entregas y cobertura',
              subtitle: _value(facts.delivery, 'Define zonas, tiempos, costos o entrega digital.'),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => DeliveryEditDialog(initial: facts.delivery),
                save: notifier.setDelivery,
              ),
            ),
          ],
        ),
        const NanoBusinessPaymentsSection(),
        const NanoBusinessBackupSection(),
      ],
    );
  }

  /// Muestra la indicación de configuración solo cuando el dato está vacío.
  String _value(String value, String emptyLabel) =>
      value.trim().isEmpty ? emptyLabel : value.trim();
}
