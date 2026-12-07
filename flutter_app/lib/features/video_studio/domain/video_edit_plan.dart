// video_edit_plan.dart — Operaciones de edición permitidas y su validación.
//
// QUÉ HACE: Define los presets que Nano puede ejecutar con FFmpeg y valida los
// rangos de recorte antes de construir cualquier comando.
// CÓMO FUNCIONA: Enumeración cerrada + `validate(total)` sin estado.
// POR QUÉ EXISTE: La UI y el ejecutor comparten un contrato tipado; el modelo
// local o el usuario nunca inyectan argumentos arbitrarios de shell.

import '../../../core/media/media_library.dart';

/// Presets disponibles en el Estudio de Video de escritorio.
enum VideoEditPreset { trim, vertical, compress, audio, gif, thumbnail }

/// Clasificación de la salida para el índice de medios del chat.
extension VideoEditPresetAsset on VideoEditPreset {
  /// Tipo de medio que produce el preset.
  MediaAssetKind get assetKind => switch (this) {
    VideoEditPreset.audio => MediaAssetKind.audio,
    VideoEditPreset.gif || VideoEditPreset.thumbnail => MediaAssetKind.image,
    _ => MediaAssetKind.video,
  };
}

/// Etiquetas y descripciones para la interfaz.
extension VideoEditPresetInfo on VideoEditPreset {
  String get label => switch (this) {
    VideoEditPreset.trim => 'Recortar',
    VideoEditPreset.vertical => 'Vertical 9:16',
    VideoEditPreset.compress => 'Comprimir',
    VideoEditPreset.audio => 'Extraer audio',
    VideoEditPreset.gif => 'GIF',
    VideoEditPreset.thumbnail => 'Miniatura',
  };

  String get description => switch (this) {
    VideoEditPreset.trim => 'Corta un segmento exacto del video.',
    VideoEditPreset.vertical => 'Reencuadra a 1080×1920 con fondo negro.',
    VideoEditPreset.compress => 'Reduce a 1280 px de ancho para compartir.',
    VideoEditPreset.audio => 'Extrae la pista de audio en MP3.',
    VideoEditPreset.gif => 'Crea un GIF animado de 640 px.',
    VideoEditPreset.thumbnail => 'Elige un fotograma representativo en PNG.',
  };
}

/// Petición de edición validada contra la duración real del archivo.
class VideoEditRequest {
  const VideoEditRequest({
    required this.preset,
    this.start,
    this.end,
  });

  final VideoEditPreset preset;

  /// Inicio del recorte; solo se usa con [VideoEditPreset.trim].
  final Duration? start;

  /// Fin del recorte; `null` significa hasta el final del video.
  final Duration? end;

  /// Devuelve el primer error legible o `null` si la petición es válida.
  String? validate(Duration total) {
    if (preset != VideoEditPreset.trim) return null;
    final from = start ?? Duration.zero;
    final to = end ?? total;
    if (from.isNegative) return 'El inicio no puede ser negativo.';
    if (!to.isNegative && to <= from) {
      return 'El fin debe ser mayor que el inicio.';
    }
    if (!total.isNegative && total > Duration.zero && to > total) {
      return 'El fin supera la duración del video.';
    }
    return null;
  }
}
