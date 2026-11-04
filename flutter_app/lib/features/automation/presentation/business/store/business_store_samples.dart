import 'package:flutter/material.dart';

/// Datos editoriales de muestra. No se serializan como inventario de ventas.
enum StoreSampleKind {
  code('Códigos', Icons.code_rounded, Color(0xFF5541CC)),
  project('Proyectos', Icons.dashboard_customize_outlined, Color(0xFF1D528E)),
  app('Aplicaciones', Icons.phone_android_rounded, Color(0xFF076A61)),
  product('Productos', Icons.inventory_2_outlined, Color(0xFF965222));

  const StoreSampleKind(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

typedef StoreSample = ({
  StoreSampleKind kind,
  String name,
  String summary,
  String description,
  String value,
  List<String> contents,
});

const storeSamples = <StoreSample>[
  (
    kind: StoreSampleKind.code,
    name: 'Flutter Starter Kit',
    value: r'$49.000 COP de ejemplo',
    summary: 'Código base para apps Flutter',
    description:
        'Ejemplo de ficha para ofrecer código fuente reutilizable. Presenta la estructura del paquete y lo que recibiría quien lo adquiera.',
    contents: [
      'Código fuente de ejemplo',
      'Componentes reutilizables',
      'Guía de instalación',
    ],
  ),
  (
    kind: StoreSampleKind.project,
    name: 'Panel de Operaciones',
    value: r'Portafolio / valor a convenir',
    summary: 'Proyecto web de gestión',
    description:
        'Ejemplo de un proyecto que reúne indicadores, registros y reportes de un equipo en un solo panel.',
    contents: [
      'Interfaz web',
      'Vista de indicadores',
      'Documentación de entrega',
    ],
  ),
  (
    kind: StoreSampleKind.app,
    name: 'Turno QR',
    value: r'$120.000 COP de ejemplo',
    summary: 'Aplicación Android de asistencia',
    description:
        'Ejemplo de ficha para una app de registro de entradas mediante códigos QR, con historial por fecha.',
    contents: [
      'Pantalla de escaneo',
      'Historial de registros',
      'Ficha de compatibilidad',
    ],
  ),
  (
    kind: StoreSampleKind.product,
    name: 'Kit de etiquetas NFC',
    value: r'$35.000 COP de ejemplo',
    summary: 'Producto físico para inventario',
    description:
        'Ejemplo de una ficha para etiquetas reutilizables que vinculan activos físicos con sus registros digitales.',
    contents: [
      'Etiquetas NFC',
      'Guía de configuración',
      'Opciones de presentación',
    ],
  ),
];
