import 'package:flutter/material.dart';
import '../../../../../core/widgets/nano_metallic_badge.dart';

/// Estado vacío del catálogo o de la vitrina, con la acción que permite avanzar.
class BusinessStoreEmptyState extends StatelessWidget {
  const BusinessStoreEmptyState({
    super.key,
    required this.isSearchOrFilter,
    required this.onAction,
  });

  final bool isSearchOrFilter;
  final VoidCallback onAction;

  /// Explica si falta una ficha real o si hay que cambiar la búsqueda.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 30),
      child: Column(
        children: [
          NanoMetallicBadge.fromColor(
            size: 46,
            accentColor: theme.colorScheme.primary,
            icon: Icon(
              isSearchOrFilter
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_outlined,
              size: 22,
              color: theme.colorScheme.onPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isSearchOrFilter ? 'Sin coincidencias' : 'Tu catálogo está vacío',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            isSearchOrFilter
                ? 'Prueba otro término o restablece los filtros.'
                : 'Crea una ficha con el nombre, precio y contenido de tu oferta.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: onAction,
            icon: Icon(
              isSearchOrFilter ? Icons.filter_alt_off_outlined : Icons.add,
            ),
            label: Text(
              isSearchOrFilter ? 'Restablecer filtros' : 'Crear ficha',
            ),
          ),
        ],
      ),
    );
  }
}
