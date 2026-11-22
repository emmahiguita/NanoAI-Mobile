import 'package:flutter/material.dart';

/// Misma celda para el texto y el tamaño PTY: usa 12sp para alojar ~50 columnas
/// en pantallas móviles estándar y evitar cortes en interfaces TUI como agy.
const terminalTextStyle = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: ['monospace'],
  fontSize: 12,
  height: 1.15,
);
