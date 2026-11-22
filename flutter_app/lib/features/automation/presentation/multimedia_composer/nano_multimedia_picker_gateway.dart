// nano_multimedia_picker_gateway.dart
//
// QUÉ HACE:
// Define el contrato e implementación para adquirir archivos multimedia reales desde Android.
// Permite capturar fotos con la cámara o seleccionar imágenes, videos, audios y documentos.
//
// CÓMO FUNCIONA:
// - [NanoMultimediaPickerGateway]: Interfaz abstracta (DIP de SOLID) para desacoplar la UI de plugins.
// - [PlatformMultimediaPickerGateway]: Implementación de producción que invoca la cámara nativa,
//   el selector de archivos del sistema y asegura los archivos copiándolos al catálogo privado de Nano.
//
// POR QUÉ:
// Evita duplicar código de selección en cada pantalla y asegura que ningún archivo temporal
// sea eliminado por el sistema operativo antes de su despacho (< 190 líneas).

import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../../../chat/domain/camera_capture_backend.dart';
import '../../../chat/infrastructure/android_camera_capture_backend.dart';
import '../../engine/platform/whatsapp_media_share.dart';
import 'nano_multimedia_draft.dart';

/// Interfaz para el selector de contenido multimedia (Dependency Inversion Principle).
abstract interface class NanoMultimediaPickerGateway {
  /// Captura una fotografía real utilizando la cámara nativa de Android.
  Future<NanoMultimediaDraft?> capturePhoto();

  /// Abre la galería oficial de imágenes para elegir una foto.
  Future<NanoMultimediaDraft?> pickImage();

  /// Abre el selector de video del sistema para elegir una grabación o clip.
  Future<NanoMultimediaDraft?> pickVideo();

  /// Abre el selector de audio para elegir una nota de voz o pista de sonido.
  Future<NanoMultimediaDraft?> pickAudio();

  /// Abre el selector de documentos para elegir un archivo PDF u ofimático.
  Future<NanoMultimediaDraft?> pickDocument();
}

/// Implementación concreta que interactúa con las APIs reales del dispositivo.
class PlatformMultimediaPickerGateway implements NanoMultimediaPickerGateway {
  /// Constructor con dependencias inyectables para pruebas o entornos desacoplados.
  const PlatformMultimediaPickerGateway({
    CameraCaptureBackend camera = const AndroidCameraCaptureBackend(),
    WhatsAppMediaShare mediaShare = const WhatsAppMediaShare(),
  })  : _camera = camera,
        _mediaShare = mediaShare;

  final CameraCaptureBackend _camera;
  final WhatsAppMediaShare _mediaShare;

  @override
  Future<NanoMultimediaDraft?> capturePhoto() async {
    final photo = await _camera.capturePhoto();
    if (photo == null) return null;

    final stablePath = await _mediaShare.copyToCatalog(
      photo.path,
      category: NanoMediaCategory.photos,
    );
    if (stablePath == null) return null;

    final stableFile = File(stablePath);
    final size = await stableFile.exists() ? await stableFile.length() : photo.sizeBytes;

    // Se limpia la captura temporal de cámara si se creó en una ruta transitoria distinta.
    if (stablePath != photo.path) {
      try {
        await File(photo.path).delete();
      } catch (_) {
        // La copia en el catálogo privado ya está resguardada de forma segura.
      }
    }

    return NanoMultimediaDraft(
      file: stableFile,
      mediaType: NanoMediaType.photo,
      fileName: photo.name,
      fileSizeBytes: size,
      mimeType: 'image/jpeg',
    );
  }

  @override
  Future<NanoMultimediaDraft?> pickImage() => _pickSingleFile(
        fileType: FileType.image,
        category: NanoMediaCategory.photos,
        mediaType: NanoMediaType.photo,
        fallbackMime: 'image/jpeg',
      );

  @override
  Future<NanoMultimediaDraft?> pickVideo() => _pickSingleFile(
        fileType: FileType.video,
        category: NanoMediaCategory.videos,
        mediaType: NanoMediaType.video,
        fallbackMime: 'video/mp4',
      );

  @override
  Future<NanoMultimediaDraft?> pickAudio() => _pickSingleFile(
        fileType: FileType.custom,
        allowedExtensions: const ['opus', 'm4a', 'mp3', 'ogg', 'wav', 'aac'],
        category: NanoMediaCategory.documents,
        mediaType: NanoMediaType.audio,
        fallbackMime: 'audio/mpeg',
      );

  @override
  Future<NanoMultimediaDraft?> pickDocument() => _pickSingleFile(
        fileType: FileType.custom,
        allowedExtensions: const ['pdf', 'doc', 'docx', 'txt', 'xls', 'xlsx'],
        category: NanoMediaCategory.documents,
        mediaType: NanoMediaType.document,
        fallbackMime: 'application/pdf',
      );

  /// Método privado reutilizable para consultar el selector del sistema,
  /// copiar a la carpeta estable y retornar el modelo de dominio.
  Future<NanoMultimediaDraft?> _pickSingleFile({
    required FileType fileType,
    required String category,
    required NanoMediaType mediaType,
    required String fallbackMime,
    List<String>? allowedExtensions,
  }) async {
    try {
      final result = await FilePicker.pickFiles(
        type: fileType,
        allowedExtensions: allowedExtensions,
        allowMultiple: false,
        withData: false,
      );
      final rawFile = result?.files.singleOrNull;
      if (rawFile?.path == null) return null;

      final original = File(rawFile!.path!);
      if (!await original.exists() || await original.length() == 0) {
        return null;
      }

      // Copia asegurada en el catálogo privado de Nano Mobile
      final stablePath = await _mediaShare.copyToCatalog(
        original.path,
        category: category,
      );
      if (stablePath == null) return null;

      final secureFile = File(stablePath);
      final size = await secureFile.length();

      return NanoMultimediaDraft(
        file: secureFile,
        mediaType: mediaType,
        fileName: rawFile.name,
        fileSizeBytes: size,
        mimeType: fallbackMime,
      );
    } catch (_) {
      // Retorna null ante cancelación del usuario o error en el picker del sistema.
      return null;
    }
  }
}
