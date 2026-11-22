import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../engine/business/meta_template_models.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve;
import '../widgets/nano_corner_menu.dart';

/// Dibuja estados y lista sin asumir que borradores son recursos aprobados.
class MetaTemplatesCollection extends StatelessWidget {
  const MetaTemplatesCollection({
    super.key,
    required this.loading,
    required this.configured,
    required this.error,
    required this.templates,
    required this.onConfigure,
    required this.onRefresh,
    required this.onEdit,
    required this.onDelete,
  });

  final bool loading;
  final bool configured;
  final String? error;
  final List<MetaMessageTemplate> templates;
  final VoidCallback onConfigure;
  final VoidCallback onRefresh;
  final ValueChanged<MetaMessageTemplate> onEdit;
  final ValueChanged<MetaMessageTemplate> onDelete;

  /// Traduce estados conocidos sin ocultar estados nuevos que Meta agregue.
  String _status(String value) => switch (value) {
    'APPROVED' => 'Aprobada',
    'REJECTED' => 'Rechazada',
    'PENDING' => 'En revisión',
    'PAUSED' => 'Pausada',
    'DISABLED' => 'Deshabilitada',
    'IN_APPEAL' => 'En apelación',
    _ => value.isEmpty ? 'Sin estado' : value,
  };

  /// Muestra carga y errores antes de pedir configurar una cuenta.
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 720;
    final bottomInset = wide
        ? 24.0
        : math.max(
            kNanoBarScrollReserve,
            MediaQuery.paddingOf(context).bottom + 20.0,
          );

    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (error != null) {
      return _empty(
        context,
        Icons.error_outline,
        error!,
        OutlinedButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      );
    }
    if (!configured) {
      return _empty(
        context,
        Icons.cloud_off_rounded,
        'Configura la conexión con Meta para consultar las plantillas de esta línea.',
        FilledButton.icon(
          onPressed: onConfigure,
          icon: const Icon(Icons.settings),
          label: const Text('Configurar conexión'),
        ),
      );
    }
    if (templates.isEmpty) {
      return _empty(
        context,
        Icons.mark_email_read_outlined,
        'Meta no devolvió plantillas para esta cuenta.',
        OutlinedButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Actualizar'),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset),
      itemCount: templates.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) => _templateRow(context, templates[index]),
    );
  }

  /// Presenta el estado oficial a todo ancho y ubica las acciones en la esquina.
  Widget _templateRow(BuildContext context, MetaMessageTemplate item) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 16, bottom: 12),
      child: NanoCornerMenuContent(
        title: Text(item.name, style: theme.textTheme.titleMedium),
        menu: NanoCornerMenu<String>(
          tooltip: 'Acciones de ${item.name}',
          onSelected: (action) {
            if (action == 'edit') onEdit(item);
            if (action == 'delete') onDelete(item);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Editar')),
            PopupMenuItem(value: 'delete', child: Text('Eliminar')),
          ],
        ),
        body: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: Text(
            '${_status(item.status)} · ${item.category} · ${item.language}\n${item.components.length} componentes',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(
    BuildContext context,
    IconData icon,
    String message,
    Widget action,
  ) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          action,
        ],
      ),
    ),
  );
}
