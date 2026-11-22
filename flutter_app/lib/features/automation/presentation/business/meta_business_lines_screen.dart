import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';
import 'meta_inbox_screen.dart';
import 'nano_business_sections.dart';

/// Las líneas son declaraciones del dueño: no implican registro o conexión Meta.
/// Cada entrada usa claves independientes y mantiene su ámbito al abrir un chat.
class MetaBusinessLinesScreen extends StatelessWidget {
  const MetaBusinessLinesScreen({super.key});

  /// Abre la bandeja y las plantillas con la misma identidad de línea.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Scaffold(
      backgroundColor: visual.canvas,
      appBar: AppBar(title: const Text('Líneas del negocio')),
      body: SafeArea(
        child: NanoBusinessList(
          children: [
            NanoBusinessSection(
              'Líneas registradas en Nano',
              children: [
                for (final number in ['3203527283', '3225133665'])
                  ListTile(
                    leading: const Icon(Icons.business_outlined),
                    title: Text(number),
                    subtitle: const Text('Conexión, bandeja y plantillas'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MetaInboxScreen(
                          lineId: 'line_$number',
                          lineLabel: number,
                        ),
                      ),
                    ),
                  ),
                const Divider(height: 1),
                ListTile(
                  title: Text(
                    'Conexión anterior',
                    style: TextStyle(
                      color: visual.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Abre la conexión guardada antes de configurar líneas por separado.',
                    style: TextStyle(color: visual.textMuted),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MetaInboxScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
