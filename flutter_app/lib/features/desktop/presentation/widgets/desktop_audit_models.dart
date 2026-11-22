import 'package:flutter/material.dart';

/// Especificación inmutable de una aplicación gráfica auditable del entorno escritorio.
class DesktopAppSpec {
  const DesktopAppSpec({
    required this.packageName,
    required this.appId,
    required this.label,
    required this.role,
    required this.icon,
  });

  final String packageName;
  final String appId;
  final String label;
  final String role;
  final IconData icon;
}

/// Catálogo oficial de utilidades gráficas verificadas para NanoAI Desktop.
const List<DesktopAppSpec> kDesktopAuditApps = [
  DesktopAppSpec(
    packageName: 'lxterminal',
    appId: 'lxterminal',
    label: 'LXTerminal',
    role: 'Terminal gráfica',
    icon: Icons.terminal_rounded,
  ),
  DesktopAppSpec(
    packageName: 'pcmanfm',
    appId: 'pcmanfm',
    label: 'PCManFM',
    role: 'Archivos y escritorio',
    icon: Icons.folder_rounded,
  ),
  DesktopAppSpec(
    packageName: 'mousepad',
    appId: 'mousepad',
    label: 'Mousepad',
    role: 'Editor de texto',
    icon: Icons.edit_note_rounded,
  ),
  DesktopAppSpec(
    packageName: 'xpdf',
    appId: 'xpdf',
    label: 'Xpdf',
    role: 'Visor PDF',
    icon: Icons.description_rounded,
  ),
  DesktopAppSpec(
    packageName: 'file-roller',
    appId: 'file-roller',
    label: 'File Roller',
    role: 'Compresor gráfico',
    icon: Icons.unarchive_rounded,
  ),
  DesktopAppSpec(
    packageName: 'feh',
    appId: 'feh',
    label: 'feh',
    role: 'Imágenes y fondo',
    icon: Icons.image_rounded,
  ),
];
