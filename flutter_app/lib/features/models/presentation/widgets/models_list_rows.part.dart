// models_list_rows.part.dart — Filas planas de secciones e ítems para ModelsListSection.
// QUÉ HACE: Convierte listas agrupadas de modelos en una secuencia plana para SliverList.builder.
// POR QUÉ: Desacopla la agrupación de la presentación y mantiene models_list_section.dart < 199 líneas.
part of 'models_list_section.dart';

sealed class _ListRow {
  const _ListRow();
}

final class _DividerRow extends _ListRow {
  final String label;
  final double topGap;
  const _DividerRow(this.label, {this.topGap = 0});
}

final class _SectionHeaderRow extends _ListRow {
  final String title;
  final int count;
  const _SectionHeaderRow(this.title, this.count);
}

final class _ModelRow extends _ListRow {
  final UnifiedModelItem item;
  const _ModelRow(this.item);
}

List<_ListRow> _flattenModelRows(
  List<UnifiedModelItem> items,
  String activeFilter,
) {
  if (activeFilter != 'Todos') {
    return [
      _DividerRow('$activeFilter · ${items.length}'),
      for (final item in items) _ModelRow(item),
    ];
  }
  final installed = items.where((i) => i.installed).toList();
  final available = items.where((i) => !i.installed).toList();
  final rows = <_ListRow>[];
  if (installed.isNotEmpty) {
    rows.add(_DividerRow('Instalados · ${installed.length}'));
    for (final item in installed) {
      rows.add(_ModelRow(item));
    }
  }
  if (available.isNotEmpty) {
    rows.add(
      _DividerRow('Catálogo', topGap: installed.isNotEmpty ? 8 : 0),
    );
    final grouped = <String, List<UnifiedModelItem>>{};
    for (final it in available) {
      grouped.putIfAbsent(it.sectionTitle, () => []).add(it);
    }
    for (final entry in grouped.entries) {
      rows.add(_SectionHeaderRow(entry.key, entry.value.length));
      for (final item in entry.value) {
        rows.add(_ModelRow(item));
      }
    }
  }
  return rows;
}
