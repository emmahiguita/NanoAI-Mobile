import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/business_product.dart';
import '../business/business_library_file_thumbnail.dart';
import '../business/store/business_store_media_view.dart';

enum NanoBroadcastCatalog { library, store }

/// Submenú del botón + que muestra solo archivos o productos ya guardados.
class NanoBroadcastCatalogMenu extends ConsumerStatefulWidget {
  const NanoBroadcastCatalogMenu({
    super.key,
    required this.catalog,
    required this.onBack,
    required this.onPick,
  });

  final NanoBroadcastCatalog catalog;
  final VoidCallback onBack;
  final ValueChanged<Object> onPick;

  @override
  ConsumerState<NanoBroadcastCatalogMenu> createState() =>
      _NanoBroadcastCatalogMenuState();
}

class _NanoBroadcastCatalogMenuState
    extends ConsumerState<NanoBroadcastCatalogMenu> {
  late final Future<List<Object>> _items;

  /// Espera la carga del negocio una vez por apertura del submenú.
  @override
  void initState() {
    super.initState();
    _items = _load();
  }

  Future<List<Object>> _load() async {
    await ref.read(businessFactsNotifierProvider.notifier).ready;
    if (!mounted) return const [];
    final facts = ref.read(businessFactsNotifierProvider);
    if (widget.catalog == NanoBroadcastCatalog.store) return facts.products;

    const library = BusinessDocumentLibrary();
    final business = facts.businessName.trim();
    final storage = await library.resolveStorageBusiness(
      business.isEmpty ? 'Servicios Tecnológicos de DevEmmai' : business,
    );
    return library.list(storage, BusinessDocumentLibrary.allCategory);
  }

  /// Un solo desplazamiento conserva el regreso y los resultados con poco espacio.
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Object>>(
    future: _items,
    builder: (context, snapshot) {
      final entries = snapshot.data ?? const [];
      final store = widget.catalog == NanoBroadcastCatalog.store;
      return ListView.builder(
        primary: false,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: entries.isEmpty ? 2 : entries.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return ListTile(
              leading: const Icon(Icons.arrow_back_rounded, size: 18),
              title: Text(store ? 'Productos de Tienda' : 'Biblioteca'),
              onTap: widget.onBack,
            );
          }
          if (entries.isEmpty) {
            final status = snapshot.hasError
                ? 'No se pudo cargar el listado.'
                : snapshot.connectionState != ConnectionState.done
                ? 'Cargando…'
                : store
                ? 'Aún no hay productos guardados.'
                : 'Aún no hay documentos guardados.';
            return ListTile(title: Text(status));
          }
          final item = entries[index - 1];
          return switch (item) {
            BusinessProduct() => ListTile(
              leading: BusinessStoreMediaView(
                mediaPath: item.imagePath,
                width: 40,
                height: 40,
              ),
              title: Text(item.name),
              subtitle: Text(item.priceLabel),
              onTap: () => widget.onPick(item),
            ),
            BusinessDocument() => ListTile(
              leading: BusinessLibraryFileThumbnail(document: item),
              title: Text(item.name),
              subtitle: Text(item.category),
              onTap: () => widget.onPick(item),
            ),
            _ => const SizedBox.shrink(),
          };
        },
      );
    },
  );
}
