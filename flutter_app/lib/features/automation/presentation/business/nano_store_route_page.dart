import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../engine/business/business_facts_providers.dart';
import 'business_document_library_dialog.dart';
import 'business_library_section_tabs.dart';

/// Página de ruta `/store` dentro del shell de navegación principal de Nano.
/// Conecta el catálogo comercial con la barra inferior de navegación para que
/// el usuario pueda saltar entre Tienda, Inicio, Modelos y Terminal sin salir.
class NanoStoreRoutePage extends ConsumerWidget {
  final BusinessLibrarySection initialSection;

  const NanoStoreRoutePage({
    super.key,
    this.initialSection = BusinessLibrarySection.store,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = ref.watch(businessFactsNotifierProvider);
    return BusinessDocumentLibraryDialog(
      key: ValueKey('store-${initialSection.name}'),
      facts: facts,
      initialSection: initialSection,
    );
  }
}
