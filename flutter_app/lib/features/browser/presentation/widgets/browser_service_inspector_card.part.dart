part of 'browser_service_inspector_sheet.dart';

/// Tarjeta expandible de un dominio / microservicio detectado en la pestaña activa.
class _ServiceHostCard extends StatelessWidget {
  const _ServiceHostCard({
    required this.host,
    required this.resources,
    required this.isTracker,
  });

  final String host;
  final List<BrowserInspectedResource> resources;
  final bool isTracker;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        leading: Icon(
          isTracker ? Icons.warning_amber_rounded : Icons.dns_outlined,
          size: 18,
          color: isTracker ? Colors.amber : null,
        ),
        title: Text(host, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${resources.length} petición(es)'
          '${isTracker ? ' · Tracker conocido' : ''}',
        ),
        children: [
          for (final r in resources.take(25))
            ListTile(
              dense: true,
              title: Text(r.path, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${r.method.isNotEmpty ? '${r.method} ' : ''}'
                '${r.status > 0 ? '[${r.status}] · ' : ''}'
                '${r.initiator} · ${r.durationMs} ms'
                '${r.isExecutable ? ' · Ejecutable' : ''}',
              ),
            ),
        ],
      ),
    );
  }
}
