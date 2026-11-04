import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/automation/engine/business/business_facts_providers.dart';
import '../../../features/automation/presentation/business/business_document_library_dialog.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import '../../router/app_router.dart';

/// Coordina una apertura comercial desde drawer o FAB sin depender de su animación.
class NanoLibraryNavigation {
  bool _opening = false;

  /// Espera datos antes de cerrar el menú, usa el Navigator real y evita dobles taps.
  /// Si el propietario desaparece durante la carga, no abre otra ruta ni reintenta.
  Future<void> open({
    required BuildContext ownerContext,
    required WidgetRef ref,
    required VoidCallback closeMenu,
    required BusinessLibrarySection section,
  }) async {
    if (_opening) return;
    _opening = true;
    try {
      await ref.read(businessFactsNotifierProvider.notifier).ready;
      if (!ownerContext.mounted) return;
      final target = AppRouter.rootNavigatorKey.currentState?.overlay?.context;
      if (target == null || !target.mounted) return;
      final facts = ref.read(businessFactsNotifierProvider);
      closeMenu();
      await BusinessDocumentLibraryDialog.show(
        target,
        facts,
        initialSection: section,
      );
    } catch (_) {
      if (!ownerContext.mounted) return;
      final target = AppRouter.rootNavigatorKey.currentState?.overlay?.context;
      if (target != null && target.mounted) {
        ScaffoldMessenger.maybeOf(target)?.showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo abrir la biblioteca. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      _opening = false;
    }
  }
}
