import 'package:flutter/material.dart';

/// Muestra los destinatarios elegidos con opción de quitar cualquiera con 1 toque
/// sin convertir una difusión grande en una pared de etiquetas (< 100 líneas).
class NanoBroadcastRecipientNames extends StatefulWidget {
  const NanoBroadcastRecipientNames({
    super.key,
    required this.names,
    this.onRemove,
  });

  final List<String> names;
  final ValueChanged<String>? onRemove;

  @override
  State<NanoBroadcastRecipientNames> createState() =>
      _NanoBroadcastRecipientNamesState();
}

class _NanoBroadcastRecipientNamesState
    extends State<NanoBroadcastRecipientNames> {
  bool _expanded = false;

  /// Conserva el orden de selección y permite quitar destinatarios o expandir la lista.
  @override
  Widget build(BuildContext context) {
    const limit = 5;
    final names = widget.names;
    if (names.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final name in _expanded ? names : names.take(limit))
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  10,
                  5,
                  widget.onRemove != null ? 6 : 10,
                  5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    if (widget.onRemove != null) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => widget.onRemove!(name),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (names.length > limit)
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(
                _expanded ? 'Ver menos' : '+${names.length - limit} más',
              ),
            ),
        ],
      ),
    );
  }
}
