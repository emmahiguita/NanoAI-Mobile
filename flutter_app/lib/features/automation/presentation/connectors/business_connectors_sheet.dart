import 'package:flutter/material.dart' hide DataTable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../engine/connectors/business_connector_models.dart';
import '../../engine/connectors/business_data_connector_service.dart';
import '../automation_visual_theme.dart';
import 'business_connector_actions.dart';
import 'business_source_option_tile.dart';

// business_connectors_sheet.dart
//
// QUÉ HACE:
// Presenta el panel modal con las fuentes empresariales disponibles (Excel, CSV, Google Sheets, SQLite y REST).
//
// CÓMO FUNCIONA:
// - Delega selección, autenticación remota y carga a BusinessConnectorActions.
// - Se presenta directamente dentro de `showNanoGlassWindow` sin envolver otro `Dialog` duplicado.
// - Usa `SingleChildScrollView` para adaptarse a modo vertical y horizontal sin overflow.
//
// POR QUÉ:
// Elimina la ventana doble y garantiza una experiencia limpia y adaptable (< 130 líneas).

class BusinessConnectorsSheet extends ConsumerWidget {
  const BusinessConnectorsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showNanoGlassWindow<void>(
      context: context,
      useRootNavigator: true,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (_) => const BusinessConnectorsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visual = AutomationVisual.of(context);
    final service = ref.read(businessDataConnectorServiceProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 48, 10),
            child: Row(
              children: [
                Icon(Icons.hub_rounded, color: visual.accent, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Conectar datos',
                        style: TextStyle(
                          color: visual.text,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Importa tu catálogo desde archivos o sistemas',
                        style: TextStyle(color: visual.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          BusinessSourceOptionTile(
            icon: Icons.table_view_rounded,
            title: 'Excel y CSV (.xlsx, .csv)',
            subtitle: 'Importa tus productos desde un archivo local',
            badge: 'Local',
            onTap: () =>
                BusinessConnectorActions.pickLocalFile(context, service),
          ),
          BusinessSourceOptionTile(
            icon: Icons.cloud_download_rounded,
            title: 'Google Sheets',
            subtitle: 'Mantén actualizados tus datos comerciales online',
            badge: 'Online',
            onTap: () => BusinessConnectorActions.promptUrl(
              context,
              service,
              BusinessSourceType.googleSheets,
            ),
          ),
          BusinessSourceOptionTile(
            icon: Icons.storage_rounded,
            title: 'Base de datos SQLite',
            subtitle: 'Conecta inventario y catálogo desde archivo .db local',
            badge: 'Avanzado',
            onTap: () =>
                BusinessConnectorActions.pickSqliteFile(context, service),
          ),
          BusinessSourceOptionTile(
            icon: Icons.api_rounded,
            title: 'Sistema empresarial REST',
            subtitle: 'Conexión segura mediante API autorizada (JSON)',
            badge: 'API',
            onTap: () => BusinessConnectorActions.promptUrl(
              context,
              service,
              BusinessSourceType.restApi,
            ),
          ),
        ],
      ),
    );
  }
}
