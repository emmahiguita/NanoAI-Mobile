import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';
import 'meta_inbox_screen.dart';

/// Las líneas son declaraciones del dueño: no implican registro o conexión Meta.
/// Cada entrada usa claves independientes y mantiene su ámbito al abrir un chat.
class MetaBusinessLinesScreen extends StatelessWidget {
  const MetaBusinessLinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Scaffold(
      backgroundColor: visual.canvas,
      appBar: AppBar(title: const Text('Líneas del negocio')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Conecta cada línea después de registrarla en Meta. '
              'Guardar una conexión no confirma su activación.',
              style: TextStyle(color: visual.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            for (final number in ['3203527283', '3225133665'])
              Card(
                child: ListTile(
                  leading: const Icon(Icons.business_outlined),
                  title: Text(number),
                  subtitle: const Text('Ver bandeja y configurar conexión'),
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
              ),
            const SizedBox(height: 16),
            ListTile(
              title: Text(
                'Conexión anterior',
                style: TextStyle(
                  color: visual.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Conserva la configuración existente, si la hay.',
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
      ),
    );
  }
}
