// database_studio_screen.dart
//
// QUÉ HACE:
// Pantalla principal del Estudio de Base de Datos y SQL en Terminal con diseño
// tabular rectilíneo (sin tarjetas redondeadas) y soporte de zoom con dos dedos.
//
// CÓMO FUNCIONA:
// - Sobrescribe localmente CardTheme y ChipTheme con bordes rectos (BorderRadius.zero)
//   para evitar que PaginatedDataTable y tarjetas de datos muestren esquinas curvas.
// - Envuelve el área de trabajo en DatabaseZoomViewport para ampliar o reducir
//   el zoom con dos dedos como en el navegador, más botón rápido en la AppBar.
//
// POR QUÉ:
// Aplica SOLID y Clean Architecture manteniendo cada responsabilidad bajo 199 líneas.

library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import '../../application/database_studio_controller.dart';
import '../widgets/database_studio_actions.dart';
import '../widgets/database_zoom_controller.dart';
import '../widgets/database_zoom_viewport.dart';
import 'database_studio_landscape_view.dart';
import 'database_studio_portrait_view.dart';

class DatabaseStudioScreen extends ConsumerStatefulWidget {
  const DatabaseStudioScreen({super.key});

  @override
  ConsumerState<DatabaseStudioScreen> createState() =>
      _DatabaseStudioScreenState();
}

class _DatabaseStudioScreenState extends ConsumerState<DatabaseStudioScreen> {
  late final TextEditingController _queryController;
  late final DatabaseStudioController _controller;
  late final DatabaseZoomController _zoomController;
  late final AppLifecycleListener _lifecycle;
  bool _routeVisible = false;

  /// Vincula el editor, el controlador de zoom y el sondeo de Sheets a la pantalla.
  @override
  void initState() {
    super.initState();
    _controller = ref.read(databaseStudioControllerProvider.notifier);
    _zoomController = DatabaseZoomController();
    _queryController = TextEditingController(
      text: _controller.currentState.currentQuery,
    );
    _lifecycle = AppLifecycleListener(
      onStateChange: (_) => _updateSheetsVisibility(),
    );
  }

  /// Lee la visibilidad de la rama de navegación antes de programar el sondeo.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = TickerMode.of(context);
    _updateSheetsVisibility();
  }

  /// Combina la rama activa con el estado de primer plano de la app.
  void _updateSheetsVisibility() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _controller.setSheetsVisible(
      _routeVisible &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed),
    );
  }

  /// Libera el editor, el controlador de zoom y detiene sondeos al desmontar.
  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.setSheetsVisible(false);
    _zoomController.dispose();
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final colors = NanoThemeExtension.of(context).colors;
    final state = ref.watch(databaseStudioControllerProvider);
    final controller = ref.read(databaseStudioControllerProvider.notifier);
    final outline = colors.outlineVariant.withValues(alpha: 0.45);

    ref.listen<DatabaseStudioState>(databaseStudioControllerProvider, (
      _,
      next,
    ) {
      if (_queryController.text == next.currentQuery) return;
      _queryController.value = TextEditingValue(
        text: next.currentQuery,
        selection: TextSelection.collapsed(offset: next.currentQuery.length),
      );
    });

    return Theme(
      data: baseTheme.copyWith(
        cardTheme: baseTheme.cardTheme.copyWith(
          elevation: 0,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          color: colors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: outline, width: 1),
          ),
        ),
        chipTheme: baseTheme.chipTheme.copyWith(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: outline, width: 1),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.surface.withValues(alpha: 0.95),
          elevation: 0,
          titleSpacing: 12,
          title: const Text('Base de datos'),
          actions: [
            DatabaseZoomButton(controller: _zoomController, colors: colors),
            DatabaseStudioActions(
              controller: controller,
              state: state,
              colors: colors,
            ),
          ],
        ),
        body: DatabaseZoomViewport(
          controller: _zoomController,
          colors: colors,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
              if (constraints.maxWidth >= NanoBreakpoints.compactMax * scale) {
                return DatabaseStudioLandscapeView(
                  state: state,
                  controller: controller,
                  queryController: _queryController,
                  colors: colors,
                );
              }
              return DatabaseStudioPortraitView(
                state: state,
                controller: controller,
                queryController: _queryController,
                colors: colors,
              );
            },
          ),
        ),
      ),
    );
  }
}
