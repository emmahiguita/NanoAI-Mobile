// nano_multimedia_draft.dart
//
// QUÉ HACE:
// Representa el modelo de dominio inmutable para un borrador multimedia en Nano Mobile.
// Agrupa el texto escrito junto con el archivo multimedia adjunto (foto, video, audio o documento).
//
// CÓMO FUNCIONA:
// - Define [NanoMediaType] para identificar explícitamente la categoría del contenido.
// - Modela [NanoMultimediaDraft] con campos inmutables y métodos utilitarios puros.
// - Permite copiar y modificar el estado con [copyWith] sin mutar instancias existentes.
//
// POR QUÉ:
// Aplica el Principio de Responsabilidad Única (SRP) de SOLID: separa los datos del borrador
// de la lógica de interfaz de usuario y de las llamadas al sistema operativo (< 120 líneas).

import 'dart:io';

/// Tipo de contenido multimedia soportado por el compositor de Nano.
enum NanoMediaType { text, photo, video, audio, document }

/// Modelo inmutable que encapsula un borrador listo para envío o previsualización.
class NanoMultimediaDraft {
  /// Constructor principal inmutable.
  const NanoMultimediaDraft({
    this.text = '',
    this.headline = '',
    this.file,
    this.mediaType = NanoMediaType.text,
    this.fileName,
    this.fileSizeBytes,
    this.mimeType,
    this.recipients = const [],
  });

  /// Instancia vacía reutilizable como estado inicial.
  static const empty = NanoMultimediaDraft();

  /// Texto complementario o mensaje redactado por el usuario.
  final String text;

  /// Título opcional de difusión, separado del cuerpo editable.
  final String headline;

  /// WhatsApp usa asteriscos para la negrita, también al enviar pies de archivo.
  String get whatsAppText {
    final title = headline.trim();
    if (title.isEmpty) return text;
    final cleanTitle = title.replaceAll('*', '').trim();
    return [
      if (cleanTitle.isNotEmpty) '*$cleanTitle*',
      if (text.trim().isNotEmpty) text.trim(),
    ].join('\n\n');
  }

  /// Archivo físico preparado en el almacenamiento local seguro.
  final File? file;

  /// Clasificación del contenido multimedia.
  final NanoMediaType mediaType;

  /// Nombre legible del archivo (ej. "reporte_mensual.pdf" o "foto_001.jpg").
  final String? fileName;

  /// Tamaño en bytes del archivo para comprobación de límites y visualización.
  final int? fileSizeBytes;

  /// Tipo MIME detectado para el despacho del sistema.
  final String? mimeType;

  /// Lista de destinatarios seleccionados desde el reconocimiento de contactos de Nano.
  final List<String> recipients;

  /// Indica si el borrador contiene un archivo multimedia adjunto.
  bool get hasAttachment => file != null && mediaType != NanoMediaType.text;

  /// Indica si el borrador está completamente vacío (sin texto ni archivo).
  bool get isEmpty => !canDispatch;

  /// Indica si el borrador tiene contenido válido para ser enviado.
  bool get canDispatch => whatsAppText.trim().isNotEmpty || hasAttachment;

  /// Ruta absoluta del archivo local, si existe.
  String? get filePath => file?.path;

  /// Reemplaza todos los metadatos del adjunto sin heredar el MIME anterior.
  NanoMultimediaDraft withAttachment(NanoMultimediaDraft attachment) =>
      NanoMultimediaDraft(
        text: text,
        headline: headline,
        recipients: recipients,
        file: attachment.file,
        mediaType: attachment.mediaType,
        fileName: attachment.fileName,
        fileSizeBytes: attachment.fileSizeBytes,
        mimeType: attachment.mimeType,
      );

  /// Representación formateada del tamaño en KB o MB.
  String get formattedSize {
    final bytes = fileSizeBytes ?? 0;
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).toStringAsFixed(1);
      return '$kb KB';
    }
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return '$mb MB';
  }

  /// Crea una copia inmutable del borrador reemplazando únicamente los campos provistos.
  NanoMultimediaDraft copyWith({
    String? text,
    String? headline,
    File? file,
    NanoMediaType? mediaType,
    String? fileName,
    int? fileSizeBytes,
    String? mimeType,
    List<String>? recipients,
    bool clearAttachment = false,
  }) {
    return NanoMultimediaDraft(
      text: text ?? this.text,
      headline: headline ?? this.headline,
      file: clearAttachment ? null : (file ?? this.file),
      mediaType: clearAttachment
          ? NanoMediaType.text
          : (mediaType ?? this.mediaType),
      fileName: clearAttachment ? null : (fileName ?? this.fileName),
      fileSizeBytes: clearAttachment
          ? null
          : (fileSizeBytes ?? this.fileSizeBytes),
      mimeType: clearAttachment ? null : (mimeType ?? this.mimeType),
      recipients: recipients ?? this.recipients,
    );
  }

  @override
  String toString() =>
      'NanoMultimediaDraft(type: $mediaType, name: $fileName, text: "$text", recipients: $recipients)';
}
