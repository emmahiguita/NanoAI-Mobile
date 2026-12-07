// nano_desktop_workspace_provider.dart — Estado del espacio de trabajo multi-herramienta PC (< 110 líneas).
//
// QUÉ HACE:
// Administra pestañas y herramientas visibles en paralelo dentro del workspace de escritorio.
//
// CÓMO FUNCIONA:
// Mantiene selección, herramientas paralelas y proporción mediante Riverpod sin duplicar vistas.
//
// POR QUÉ EXISTE:
// Separa el estado del workspace multi-panel de su capa visual (SRP, < 199 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'nano_desktop_workspace_models.part.dart';

/// Mantiene transiciones coherentes entre pestañas y vistas paralelas del workspace.
class NanoDesktopWorkspaceNotifier
    extends StateNotifier<NanoDesktopWorkspaceState> {
  NanoDesktopWorkspaceNotifier() : super(const NanoDesktopWorkspaceState());

  void togglePane() {
    if (state.isOpen) {
      state = state.copyWith(isOpen: false);
    } else {
      final tabs = state.openTabs.isEmpty
          ? const [DesktopWorkspaceTool.chat]
          : state.openTabs;
      state = state.copyWith(
        isOpen: true,
        openTabs: tabs,
        activeTab: tabs.contains(state.activeTab)
            ? state.activeTab
            : tabs.first,
      );
    }
  }

  /// Abre o enfoca una herramienta en el panel principal del workspace.
  void openTool(DesktopWorkspaceTool tool) {
    final tabs = state.openTabs.contains(tool)
        ? state.openTabs
        : [...state.openTabs, tool];
    state = state.copyWith(
      isOpen: true,
      openTabs: tabs,
      activeTab: tool,
      parallelTools: state.parallelTools.where((t) => t != tool).toList(),
    );
  }

  /// Selecciona una pestaña y conserva las vistas paralelas intercambiándolas sin duplicados.
  void selectTab(DesktopWorkspaceTool tool) {
    if (!state.openTabs.contains(tool)) {
      openTool(tool);
      return;
    }
    final parallel = state.parallelTools.contains(tool)
        ? [...state.parallelTools.where((t) => t != tool), state.activeTab]
        : state.parallelTools;
    state = state.copyWith(
      isOpen: true,
      activeTab: tool,
      parallelTools: parallel,
    );
  }

  /// Muestra una pestaña soltada como columna si cabe en el ancho disponible.
  bool showParallelPane(DesktopWorkspaceTool tool, {required int maxPanes}) {
    if (tool == state.activeTab ||
        state.parallelTools.contains(tool) ||
        state.parallelTools.length + 1 >= maxPanes) {
      return false;
    }
    final tabs = state.openTabs.contains(tool)
        ? state.openTabs
        : [...state.openTabs, tool];
    state = state.copyWith(
      isOpen: true,
      openTabs: tabs,
      parallelTools: [...state.parallelTools, tool],
    );
    return true;
  }

  /// Quita una vista paralela y mantiene su pestaña disponible en la barra superior.
  void closeParallelPane(DesktopWorkspaceTool tool) {
    state = state.copyWith(
      parallelTools: state.parallelTools.where((t) => t != tool).toList(),
    );
  }

  /// Alterna una pestaña dentro o fuera del mosaico paralelo con un clic.
  void toggleParallelPane(DesktopWorkspaceTool tool, {required int maxPanes}) {
    if (tool == state.activeTab) return;
    if (state.parallelTools.contains(tool)) {
      closeParallelPane(tool);
    } else {
      showParallelPane(tool, maxPanes: maxPanes);
    }
  }

  /// Muestra todas las pestañas abiertas en mosaico simultáneo hasta el máximo funcional.
  void tileAllOpenTabs({required int maxPanes}) {
    if (maxPanes <= 1 || state.openTabs.length <= 1) return;
    final alreadyTiled = state.parallelTools.length >=
        (state.openTabs.length - 1).clamp(0, maxPanes - 1);
    if (alreadyTiled) {
      state = state.copyWith(parallelTools: const []);
      return;
    }
    final others = state.openTabs
        .where((t) => t != state.activeTab)
        .take(maxPanes - 1)
        .toList(growable: false);
    state = state.copyWith(isOpen: true, parallelTools: others);
  }

  /// Cierra una pestaña y promueve una vista paralela si se cierra la herramienta activa.
  void closeTab(DesktopWorkspaceTool tool) {
    final next = state.openTabs.where((t) => t != tool).toList(growable: false);
    if (next.isEmpty) {
      state = state.copyWith(
        isOpen: false,
        openTabs: const [],
        parallelTools: const [],
      );
      return;
    }
    final promoted = state.activeTab == tool && state.parallelTools.isNotEmpty
        ? state.parallelTools.first
        : null;
    final nextParallel = state.parallelTools
        .where((t) => t != tool && t != promoted)
        .toList(growable: false);
    state = state.copyWith(
      openTabs: next,
      activeTab:
          promoted ?? (state.activeTab == tool ? next.last : state.activeTab),
      parallelTools: nextParallel,
    );
  }

  void setSplitRatio(double ratio) {
    state = state.copyWith(splitRatio: ratio.clamp(0.18, 0.88));
  }

  /// Ajusta el ancho relativo entre dos columnas adyacentes del mosaico multi-panel.
  void resizeGridColumn(int boundaryIndex, int totalCols, double deltaFraction) {
    final next = _adjustWeights(state.colWeights, boundaryIndex, totalCols, deltaFraction);
    state = state.copyWith(colWeights: next);
  }

  /// Ajusta el alto relativo entre dos filas adyacentes del mosaico multi-panel.
  void resizeGridRow(int boundaryIndex, int totalRows, double deltaFraction) {
    final next = _adjustWeights(state.rowWeights, boundaryIndex, totalRows, deltaFraction);
    state = state.copyWith(rowWeights: next);
  }

  /// Restablece proporciones iguales en columnas y filas del mosaico.
  void resetGridWeights() {
    state = state.copyWith(colWeights: const [], rowWeights: const []);
  }

  List<double> _adjustWeights(
    List<double> current,
    int idx,
    int count,
    double delta,
  ) {
    final w = current.length == count
        ? List<double>.from(current)
        : List<double>.filled(count, 1.0 / count);
    if (idx < 0 || idx >= count - 1) return w;
    final minW = (0.16).clamp(0.10, 0.45 / count * 2);
    final pair = w[idx] + w[idx + 1];
    final nextA = (w[idx] + delta).clamp(minW, pair - minW);
    w[idx] = nextA;
    w[idx + 1] = pair - nextA;
    return w;
  }
}

final nanoDesktopWorkspaceProvider =
    StateNotifierProvider<
      NanoDesktopWorkspaceNotifier,
      NanoDesktopWorkspaceState
    >((ref) => NanoDesktopWorkspaceNotifier());
