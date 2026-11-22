part of 'nano_external_surface.dart';

/// Monta el mismo panel sobre la ruta Android y conserva el dueño de voz.
extension _NanoExternalPanel on _NanoExternalSurfaceState {
  /// Se ejecuta dentro de la ruta externa: historial/adjuntos encuentran su
  /// Navigator en vez de intentar usar el navegador principal oculto.
  Widget panelRoute(BuildContext _) => ValueListenableBuilder<int>(
    valueListenable: NanoFloatingWrapper.externalRevision,
    builder: (_, _, _) {
      final session = NanoFloatingWrapper.externalSession;
      if (session == null) return const SizedBox.shrink();
      _attachControllerListener(session.controller);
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
              padding: const EdgeInsets.all(6),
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
                      child: AnimatedBuilder(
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
}
