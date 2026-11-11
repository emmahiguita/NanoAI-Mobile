import 'package:flutter/material.dart';

/// Muestra los nombres elegidos sin convertir una difusión grande en una pared de etiquetas.
class NanoBroadcastRecipientNames extends StatefulWidget {
  const NanoBroadcastRecipientNames({super.key, required this.names});

  final List<String> names;

  @override
  State<NanoBroadcastRecipientNames> createState() =>
      _NanoBroadcastRecipientNamesState();
}

class _NanoBroadcastRecipientNamesState
    extends State<NanoBroadcastRecipientNames> {
  bool _expanded = false;

  /// Usa el orden de selección y permite consultar el resto en la misma pantalla.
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(name, style: theme.textTheme.labelMedium),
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
