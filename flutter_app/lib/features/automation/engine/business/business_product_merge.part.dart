part of 'business_facts_providers.dart';

/// Fusiona por ID o nombre canónico para impedir productos visualmente duplicados.
List<BusinessProduct> _mergeProducts(
  List<BusinessProduct> current,
  List<BusinessProduct> incoming,
) {
  final merged = [...current];
  for (final candidate in incoming) {
    final nameKey = normalizeText(candidate.name.trim());
    if (candidate.id.trim().isEmpty || nameKey.isEmpty) continue;
    final index = merged.indexWhere(
      (item) =>
          item.id == candidate.id || normalizeText(item.name.trim()) == nameKey,
    );
    if (index < 0) {
      merged.add(candidate);
    } else {
      // El ID durable evita romper referencias creadas antes de una importación.
      merged[index] = candidate.copyWith(id: merged[index].id);
    }
  }
  return List.unmodifiable(merged);
}
