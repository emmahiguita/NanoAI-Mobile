part of 'nano_navigation_owl_face.dart';

/// Conserva la última pose visible hasta que el atlas entrega la nueva imagen.
class _OwlPoseImage extends StatefulWidget {
  const _OwlPoseImage({
    required this.pose,
    required this.size,
    required this.cacheWidth,
    required this.reduced,
    required this.blink,
    required this.look,
  });

  final String pose;
  final double size, blink;
  final int cacheWidth;
  final bool reduced;
  final Offset look;

  @override
  State<_OwlPoseImage> createState() => _OwlPoseImageState();
}

class _OwlPoseImageState extends State<_OwlPoseImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageProvider? _ready;

  /// Resuelve la imagen con la densidad de pantalla y el tamaño de caché actuales.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  /// Cambia de imagen únicamente cuando la pose o su escalón de caché cambian.
  @override
  void didUpdateWidget(covariant _OwlPoseImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose ||
        oldWidget.cacheWidth != widget.cacheWidth) {
      _resolve();
    }
  }

  /// Evita apagar la cara durante la primera decodificación de una emoción.
  void _resolve() {
    _detach();
    final pose = widget.pose;
    final provider = ResizeImage(AssetImage(pose), width: widget.cacheWidth);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((image, synchronous) {
      image.dispose();
      if (!mounted || !identical(stream, _stream)) return;
      void showPose() {
        _ready = provider;
      }

      synchronous ? showPose() : setState(showPose);
    }, onError: (_, _) {});
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  /// Suelta el observador cuando otra pose sustituye a esta solicitud.
  void _detach() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  /// Libera la carga pendiente al desmontar esta proyección del personaje.
  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  /// Renderiza la pose resuelta sin crossfade de rostros completos: elimina
  /// ojos fantasma/dobles al cambiar de dirección o emoción y ahorra `saveLayer`.
  @override
  Widget build(BuildContext context) {
    final provider = _ready;
    return SizedBox.square(
      dimension: widget.size,
      child: provider == null
          ? null
          : Image(
              image: provider,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
    );
  }
}
