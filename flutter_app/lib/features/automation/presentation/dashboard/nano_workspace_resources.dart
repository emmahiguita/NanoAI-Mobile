import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../engine/business/business_facts_providers.dart';
import '../business/business_document_library_dialog.dart';
import '../business/business_library_section_tabs.dart';
import 'automation_row_item.dart';

/// Acceso único al catálogo y a los documentos de Nano Negocio.
class NanoWorkspaceResources extends ConsumerStatefulWidget {
  const NanoWorkspaceResources({super.key});
  @override
  ConsumerState<NanoWorkspaceResources> createState() => _ResourcesState();
}

class _ResourcesState extends ConsumerState<NanoWorkspaceResources> {
  bool _opening = false;

  /// Espera la hidratación del catálogo antes de abrirlo para evitar datos vacíos
  /// de arranque. El guard impide dos modales al pulsar rápidamente.
  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await ref.read(businessFactsNotifierProvider.notifier).ready;
      if (!mounted) return;
      await BusinessDocumentLibraryDialog.show(
        context,
        ref.read(businessFactsNotifierProvider),
        initialSection: BusinessLibrarySection.store,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir. Intenta de nuevo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Presenta una fila consistente con el sistema de filas de Inicio.
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AutomationRowItem(
        icon: CupertinoIcons.bag,
        title: 'Tienda y Biblioteca',
        subtitle: 'Catálogo de productos y documentos',
        onTap: _opening ? null : _open,
      ),
      if (_opening) const LinearProgressIndicator(minHeight: 2),
    ],
  );
}
