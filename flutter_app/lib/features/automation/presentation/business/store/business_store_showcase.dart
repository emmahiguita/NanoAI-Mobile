import 'package:flutter/material.dart';
import 'business_store_sample_cover.dart';
import 'business_store_samples.dart';
import 'business_store_search.dart';

/// Selección de fichas visuales que nunca se ofrece para comprar o enviar.
class BusinessStoreShowcase extends StatelessWidget {
  const BusinessStoreShowcase({super.key, required this.samples});
  final List<StoreSample> samples;

  /// Usa los mismos términos que el catálogo y conserva el filtro de tipo.
  static List<StoreSample> matches(String query, String category) => [
    for (final sample in storeSamples)
      if ((category.isEmpty || sample.kind.label == category) &&
          storeMatches(query, [
            sample.name,
            sample.summary,
            sample.value,
            sample.kind.label,
            sample.description,
            ...sample.contents,
          ]))
        sample,
  ];

  /// Muestra portadas en un carril que cabe incluso en ventanas angostas.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Colección de muestra', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Explora cómo presentar códigos, proyectos, apps y productos.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 52).clamp(0.0, 248.0);
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final sample in samples)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: SizedBox(
                        width: cardWidth,
                        child: _SampleCard(sample: sample),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}

class _SampleCard extends StatelessWidget {
  const _SampleCard({required this.sample});
  final StoreSample sample;

  /// Abre el detalle editorial sin habilitar acciones comerciales.
  void _open(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => _SampleDetail(sample: sample)),
  );

  /// Mantiene el nombre y el tipo en texto accesible debajo de la portada.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BusinessStoreSampleCover(kind: sample.kind),
              const SizedBox(height: 10),
              Text(sample.name, style: theme.textTheme.titleMedium),
              Text(sample.summary, style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(sample.value, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Text(
                '${sample.kind.label} · Demostración',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SampleDetail extends StatelessWidget {
  const _SampleDetail({required this.sample});
  final StoreSample sample;

  /// Describe el formato de una oferta y deja claro su estado de demostración.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Vista de ejemplo')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                BusinessStoreSampleCover(kind: sample.kind),
                const SizedBox(height: 20),
                Text(sample.kind.label, style: theme.textTheme.labelLarge),
                Text(sample.name, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(sample.description),
                const SizedBox(height: 12),
                Text(sample.value, style: theme.textTheme.titleSmall),
                const SizedBox(height: 20),
                Text(
                  'Contenido ilustrativo',
                  style: theme.textTheme.titleMedium,
                ),
                for (final item in sample.contents)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(item),
                  ),
                const SizedBox(height: 12),
                const Text('Ficha de muestra. Sin compra ni descarga.'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
