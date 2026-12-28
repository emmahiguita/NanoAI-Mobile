// nano_nav_drawer_entries.dart — Catálogo sin duplicados del menú lateral (motor, herramientas y archivos).
//
// QUÉ HACE:
// Expone los 7 destinos únicos del Menú Lateral que NO se repiten en el Dock inferior
// (Inicio, Navegador, Chat IA) ni en el FAB (Búho Flotante, Negocio, Tienda, Promociones):
// Modelos, Terminal, Estudio QA, Skills y MCP, Estudio Documental, Biblioteca y Configuración.
//
// CÓMO FUNCIONA:
// Construye la tabla declarativa para `NanoNavDrawerContent` con resaltado de ruta activa.
//
// POR QUÉ EXISTE:
// Mantiene un único hogar por función y evita que `Modelos` o `Terminal` queden huérfanos (< 65 líneas, SRP).
library;

import 'package:flutter/cupertino.dart';

import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import '../../../features/automation/presentation/widgets/nano_qa_report_sheet.dart';
import 'nano_destination.dart';

typedef NanoDrawerEntry = (String label, IconData icon, VoidCallback onTap, bool selected);

List<NanoDrawerEntry> buildNanoDrawerEntries({
  required BuildContext context,
  required NanoDestination? selected,
  required String location,
  required ValueChanged<NanoDestination> onDestinationSelected,
  required VoidCallback onCloseMenu,
  required ValueChanged<String> onPushRoute,
  required ValueChanged<BusinessLibrarySection> onOpenLibrary,
}) {
  bool isOn(String path) => location == path || location.startsWith('$path/');
  final onModels = selected == NanoDestination.models || isOn('/models');
  final onTerminal = selected == NanoDestination.terminal || isOn('/terminal');
  final onMcp = isOn('/automation/skills-mcp');
  final onDocs = isOn('/document-studio');
  final onStore = isOn('/store');
  final onSettings = selected == NanoDestination.settings;

  return [
    ('Modelos IA', onModels ? CupertinoIcons.cube_box_fill : CupertinoIcons.cube_box,
        () => onDestinationSelected(NanoDestination.models), onModels),
    ('Terminal', CupertinoIcons.chevron_left_slash_chevron_right,
        () => onDestinationSelected(NanoDestination.terminal), onTerminal),
    ('Estudio QA', CupertinoIcons.checkmark_shield, () {
      onCloseMenu();
      NanoQaReportSheet.show(context);
    }, false),
    ('Skills y MCP', onMcp ? CupertinoIcons.layers_fill : CupertinoIcons.layers,
        () => onPushRoute('/automation/skills-mcp'), onMcp),
    ('Estudio Documental', CupertinoIcons.doc_text_viewfinder,
        () => onPushRoute('/document-studio'), onDocs),
    ('Biblioteca', onStore ? CupertinoIcons.folder_fill : CupertinoIcons.folder,
        () => onOpenLibrary(BusinessLibrarySection.documents), onStore),
    ('Configuración', onSettings ? CupertinoIcons.gear_solid : CupertinoIcons.gear,
        () => onDestinationSelected(NanoDestination.settings), onSettings),
  ];
}
