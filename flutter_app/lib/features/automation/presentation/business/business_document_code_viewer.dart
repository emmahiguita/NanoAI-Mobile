// business_document_code_viewer.dart
// QUÉ HACE: Visor monospaciado de código y texto plano (.txt, .dart, .json, .py, .log) estilo Tailscale.
// CÓMO FUNCIONA: Despliega una columna de números de línea (gutter) fija y texto seleccionable con JetBrains Mono.
// POR QUÉ: Brinda claridad técnica, contraste profesional y navegación de código legible (< 180 líneas).

import 'dart:convert';
import 'package:flutter/material.dart';

/// Visor monospaciado para código fuente y texto plano con números de línea.
class BusinessDocumentCodeViewer extends StatelessWidget {
  const BusinessDocumentCodeViewer({
    super.key,
    required this.content,
    required this.ext,
  });

  final String content;
  final String ext;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = const LineSplitter().convert(content);
    final totalLines = lines.isEmpty ? 1 : lines.length;
    final lineDigits = totalLines.toString().length;
    final gutterWidth = (lineDigits * 9.0 + 20).clamp(38.0, 68.0);
    // Un solo Text para el gutter evita crear miles de widgets en archivos SQL/log largos.
    final lineNumbers = List.generate(totalLines, (i) => '${i + 1}').join('\n');

    final gutterColor = scheme.onSurfaceVariant.withValues(alpha: 0.72);
    final gutterBg = scheme.surfaceContainerLow;
    final borderSubtle = scheme.outlineVariant.withValues(alpha: 0.45);
    final textColor = scheme.onSurface;

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Gutter de números de línea
              Container(
                width: gutterWidth,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                decoration: BoxDecoration(
                  color: gutterBg,
                  border: Border(right: BorderSide(color: borderSubtle, width: 1)),
                ),
                child: Text(
                  lineNumbers,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 12,
                    height: 1.5,
                    color: gutterColor,
                  ),
                ),
              ),
              // Contenido de código / texto
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 24, 14),
                child: SelectableText(
                  content,
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 12,
                    height: 1.5,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
