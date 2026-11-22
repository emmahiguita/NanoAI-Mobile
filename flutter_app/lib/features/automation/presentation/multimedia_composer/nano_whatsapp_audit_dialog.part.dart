part of 'nano_whatsapp_safety_sheet.dart';

/// Muestra la bitácora circular encadenada (SHA-256) de decisiones de seguridad.
Future<void> _showWhatsAppSafetyAuditDialog(BuildContext context) async {
  final entries = await const SafetyAuditLog().recentEntries();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Bitácora de Seguridad'),
      content: SizedBox(
        width: double.maxFinite,
        height: 280,
        child: entries.isEmpty
            ? const Center(child: Text('Sin eventos registrados aún.'))
            : ListView.builder(
                itemCount: entries.length,
                itemBuilder: (_, i) {
                  final e = entries[i];
                  final ok = e['allowed'] == true;
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      ok ? Icons.check_circle_outline : Icons.block_rounded,
                      size: 18,
                      color: ok ? Colors.green : Colors.amber,
                    ),
                    title: Text('${e['action']}: ${e['target']}'),
                    subtitle: Text('${e['reason']} · ${e['hash'] ?? ''}'),
                  );
                },
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cerrar')),
      ],
    ),
  );
}
