import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:nanoai/core/theme/design_tokens.dart';
import '../../application/database_studio_controller.dart';
import '../../application/excel_data_encoder.dart';
import 'database_google_sheet_dialog.dart';
import 'database_html_viewer.dart';
import 'database_pdf_dialog.dart';
import 'database_shell_connect_dialog.dart';
import 'database_table_dialogs.dart';

/// Una barra compartida por los dos tamaños de ventana.
class DatabaseStudioActions extends StatelessWidget {
  const DatabaseStudioActions({
    super.key,
    required this.controller,
    required this.state,
    required this.colors,
  });

  final DatabaseStudioController controller;
  final DatabaseStudioState state;
  final NanoColors colors;

  /// Expone creación e importación primero y agrupa las demás fuentes.
  @override
  Widget build(BuildContext context) {
    final canExport =
        !state.isLoading &&
        state.activeDisplayTable?.columns.isNotEmpty == true;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Nueva tabla',
          onPressed: state.isLoading
              ? null
              : () => showCreateTable(context, controller),
          icon: const Icon(Icons.add_rounded),
        ),
        IconButton(
          tooltip: 'Importar archivo',
          onPressed: state.isLoading ? null : controller.importFileFromDevice,
          icon: const Icon(Icons.file_open_outlined),
        ),
        PopupMenuButton<String>(
          tooltip: 'Fuentes y exportación',
          enabled: !state.isLoading,
          onSelected: (action) => _handle(context, action),
          itemBuilder: (_) => [
            if (!state.isLocalWorkspace)
              const PopupMenuItem(
                value: 'local',
                child: Text('Tablas locales'),
              ),
            const PopupMenuItem(value: 'sqlite', child: Text('SQLite local')),
            const PopupMenuItem(
              value: 'route',
              child: Text('Abrir ruta local'),
            ),
            const PopupMenuItem(value: 'sheets', child: Text('Google Sheets')),
            const PopupMenuItem(
              value: 'demo',
              child: Text('Abrir ejemplo SQLite'),
            ),
            if (state.isLiveSyncActive)
              const PopupMenuItem(
                value: 'close',
                child: Text('Desconectar Sheets'),
              ),
            if (canExport) ...const [
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'xlsx',
                child: Text('Exportar Excel (.xlsx)'),
              ),
              PopupMenuItem(value: 'csv', child: Text('Exportar CSV')),
              PopupMenuItem(value: 'tsv', child: Text('Exportar TSV')),
              PopupMenuItem(value: 'html', child: Text('Ver informe HTML')),
              PopupMenuItem(value: 'pdf', child: Text('Crear informe PDF')),
            ],
          ],
        ),
      ],
    );
  }

  /// Enruta cada acción a su único controlador o diálogo existente.
  Future<void> _handle(BuildContext context, String action) async {
    switch (action) {
      case 'local':
        return controller.openLocalTables();
      case 'sqlite':
        return controller.openDefaultSqlite();
      case 'route':
        return DatabaseShellConnectDialog.show(
          context,
          controller: controller,
          colors: colors,
        );
      case 'sheets':
        return DatabaseGoogleSheetDialog.show(context, controller);
      case 'demo':
        await controller.openProfessionalDemo();
      case 'close':
        controller.clearToBlankDatabase();
      case 'html':
        final path = await controller.exportHtml();
        if (path != null && context.mounted) {
          await DatabaseHtmlViewer.show(context, path);
        }
      case 'pdf':
        return DatabasePdfDialog.show(
          context,
          controller: controller,
          colors: colors,
        );
      default:
        return _share(context, action);
    }
  }

  /// Entrega el archivo al menú nativo para guardarlo o abrirlo en otra app.
  Future<void> _share(BuildContext context, String format) async {
    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final path = format == 'xlsx'
        ? await controller.exportExcel()
        : await controller.exportDelimited(tsv: format == 'tsv');
    if (path == null || !context.mounted) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              path,
              mimeType: switch (format) {
                'xlsx' => ExcelDataEncoder.mimeType,
                'tsv' => 'text/tab-separated-values',
                _ => 'text/csv',
              },
            ),
          ],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Archivo guardado en $path. No se pudo abrir el menú para compartir.',
          ),
        ),
      );
    }
  }
}
