part of 'nano_owl_avatar.dart';

/// Precarga miniaturas de la secuencia visible y deja las poses fijas a Image.
extension _NanoOwlAvatarCache on _NanoOwlAvatarState {
  /// Evita decodificar otras poses en cada montaje del acceso y la sesión.
  void _precacheSprites() {
    if (!_motionAllowed || !_foreground) return;
    final assets = switch (widget.state) {
      NanoOwlState.sleep => NanoOwlFrames.sleepFrames,
      NanoOwlState.fly => NanoOwlFrames.flyFrames,
      NanoOwlState.idle when widget.enableRandomBlink =>
        NanoOwlFrames.blinkFrames,
      _ => const <String>[],
    };
    if (assets.isEmpty) return;
    final width = (widget.size * MediaQuery.devicePixelRatioOf(context)).ceil();
    final sequence = (widget.state, width);
    if (_precachedSequence == sequence) return;
    _precachedSequence = sequence;
    for (final asset in assets) {
      precacheImage(ResizeImage(AssetImage(asset), width: width), context);
    }
  }
}
