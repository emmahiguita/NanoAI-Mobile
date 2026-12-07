part of 'nano_external_surface.dart';

/// Ruta flotante externa sobre otras apps Android (WhatsApp, Telegram, etc.).
///
/// QUÉ HACE:
/// Monta el mismo [NanoAssistantPanel] y controlador activo cuando el usuario abre el Búho
/// fuera de Nano, reportando cambios de tamaño al `WindowManager` nativo.
///
/// CÓMO FUNCIONA:
/// Envuelve la superficie en `Material`, `SliderTheme` sin indicadores flotantes y `Overlay.wrap`
/// para garantizar cero errores `"No Overlay"`, y acota el ancho máximo en modo horizontal.
///
/// POR QUÉ EXISTE:
/// Conserva una única sesión de voz y texto dentro y fuera de la app sin duplicar estado.
extension _NanoExternalPanel on _NanoExternalSurfaceState {
  /// Construye la ruta superpuesta con Navigator y Overlay locales propios.
  Widget panelRoute(BuildContext _) => ValueListenableBuilder<int>(
    valueListenable: NanoFloatingWrapper.externalRevision,
    builder: (context, _, _) {
      final session = NanoFloatingWrapper.externalSession;
      if (session == null) return const SizedBox.shrink();
      _attachControllerListener(session.controller);
      final size = MediaQuery.sizeOf(context);
      final isLandscape = size.width > size.height;
      final maxPanelWidth = isLandscape ? 700.0 : 420.0;

      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Contraer panel flotante',
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (View.of(context).viewInsets.bottom > 0) {
                    FocusManager.instance.primaryFocus?.unfocus();
                  } else {
                    command('collapse');
                  }
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.all(isLandscape ? 4 : 6),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxPanelWidth),
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => publishSize(),
                    );
                    return false;
                  },
                  child: SizeChangedLayoutNotifier(
                    child: SizedBox(
                      key: panelKey,
                      child: Material(
                        type: MaterialType.transparency,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            showValueIndicator: ShowValueIndicator.never,
                          ),
                          child: Overlay.wrap(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedBuilder(
                                  animation: session.controller,
                                  builder: (context, _) => NanoAssistantPanel(
                                    controller: session.controller,
                                    input: session.input,
                                    audioLevel: session.audio,
                                    onVoice: session.voice.toggle,
                                    voice: session.voice,
                                    onSpeak: session.voice.read,
                                    onCollapse: () => command('collapse'),
                                    onCollapseForAction: () => command('collapse'),
                                    onDismiss: () => command('close'),
                                    onOpenApp: () => command('openNano'),
                                    onOpenBroadcast: () =>
                                        NanoExternalSurface.channel.invokeMethod<void>(
                                          'openNano',
                                          {'broadcast': true},
                                        ),
                                    showHistory: false,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildOverlayQaBar(session.controller),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _buildOverlayQaBar(NanoAiController controller) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Wrap(
        spacing: 6,
        children: [
          ActionChip(
            avatar: const Icon(Icons.account_tree_rounded, size: 16),
            label: const Text('Escanear QA'),
            onPressed: () async {
              await command('collapse');
              final res = await NanoOverlayQaBridge.scanCurrentApp();
              if (!controller.isDisposed) controller.reportStatus(res.message);
            },
          ),
          ActionChip(
            avatar: const Icon(Icons.play_arrow_rounded, size: 16),
            label: const Text('Ejecutar QA'),
            onPressed: () async {
              await command('collapse');
              final res = await NanoOverlayQaBridge.runLastSuite();
              if (!controller.isDisposed) controller.reportStatus(res.message);
            },
          ),
          ActionChip(
            avatar: const Icon(Icons.list_alt_rounded, size: 16),
            label: const Text('Scripts QA'),
            onPressed: () async {
              final names = await NanoOverlayQaBridge.listSavedSuiteNames();
              if (!mounted) return;
              if (names.isEmpty) {
                controller.reportStatus('Sin scripts QA guardados.');
                return;
              }
              final picked = await showDialog<String>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('Ejecutar script QA'),
                  children: [
                    for (final n in names.take(12))
                      SimpleDialogOption(
                        onPressed: () => Navigator.of(ctx).pop(n),
                        child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                ),
              );
              if (picked == null) return;
              await command('collapse');
              final res = await NanoOverlayQaBridge.runSuiteByName(picked);
              if (!controller.isDisposed) controller.reportStatus(res.message);
            },
          ),
        ],
      ),
    ),
  );
}
