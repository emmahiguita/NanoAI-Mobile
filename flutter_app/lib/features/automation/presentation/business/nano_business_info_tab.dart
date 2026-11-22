import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../widgets/dialogs/business_name_edit_dialog.dart';
import '../widgets/dialogs/delivery_edit_dialog.dart';
import '../widgets/dialogs/hours_edit_dialog.dart';
import '../widgets/dialogs/location_edit_dialog.dart';
import '../widgets/settings_row.dart';
import 'nano_business_sections.dart';

/// Datos que el agente consulta para identificar el negocio y atender pedidos.
class NanoBusinessInfoTab extends ConsumerWidget {
  const NanoBusinessInfoTab({super.key});

  /// Presenta los datos guardados con iconografía limpia sin fondo y lleva cada fila a su editor.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = ref.watch(businessFactsNotifierProvider);
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    return NanoBusinessList(
      children: [
        NanoBusinessSection(
          'Sede y operación',
          children: [
            SettingsRow(
              icon: CupertinoIcons.bag,
              title: 'Nombre comercial',
              subtitle: _value(
                facts.businessName,
                'Añade el nombre que verán tus clientes.',
              ),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) =>
                    BusinessNameEditDialog(initial: facts.businessName),
                save: notifier.setBusinessName,
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.location,
              title: 'Ubicación y modalidad',
              subtitle: _value(
                facts.location,
                'Indica la sede o cómo atiendes en línea.',
              ),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => LocationEditDialog(initial: facts.location),
                save: notifier.setLocation,
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.clock,
              title: 'Horario de atención',
              subtitle: _value(
                facts.hours,
                'Añade días, horas y excepciones de atención.',
              ),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => HoursEditDialog(initial: facts.hours),
                save: notifier.setHours,
              ),
            ),
            SettingsRow(
              icon: CupertinoIcons.cube_box,
              title: 'Entregas y cobertura',
              subtitle: _value(
                facts.delivery,
                'Define zonas, tiempos, costos o entrega digital.',
              ),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => DeliveryEditDialog(initial: facts.delivery),
                save: notifier.setDelivery,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Muestra la indicación de configuración solo cuando el dato está vacío.
  String _value(String value, String emptyLabel) =>
      value.trim().isEmpty ? emptyLabel : value.trim();
}
