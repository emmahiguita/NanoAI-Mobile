library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/widgets/nano_action_sheet.dart';
import 'package:nanoai/features/chat/domain/camera_capture_backend.dart';

import '../../theme/design_tokens.dart';

part 'nano_attach_sheet_content.part.dart';

/// Tipo de adjunto de archivo. [folder] adjunta un proyecto completo.
enum NanoAttachKind { photo, gallery, video, audio, document, folder }

/// Tipo de selección realizada en la ventana flotante: comando o archivo.
enum NanoAttachSelectionType { attachment, command }

/// Resultado de la elección en la ventana flotante (+).
class NanoAttachSelection {
  const NanoAttachSelection.attachment(this.attachment)
    : type = NanoAttachSelectionType.attachment,
      command = null;

  const NanoAttachSelection.command(this.command)
    : type = NanoAttachSelectionType.command,
      attachment = null;

  final NanoAttachSelectionType type;
  final NanoAttachResult? attachment;
  final String? command;
}

/// Resultado de la elección de archivo: ruta cacheada por el SAF + nombre original.
class NanoAttachResult {
  const NanoAttachResult({
    required this.kind,
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final NanoAttachKind kind;
  final String path;
  final String name;
  final int sizeBytes;
}

/// Separa la elección de adjuntos de la captura o selección de archivos.
class NanoAttachSheet {
  const NanoAttachSheet._();

  static Future<NanoAttachSelection?> show(
    BuildContext context, {
    CameraCaptureBackend camera = const AndroidCameraCaptureBackend(),
  }) async {
    final rawResult = await showNanoActionSheet<Object>(
      context: context,
      title: 'Adjuntos y herramientas',
      preferBelow: false,
      maxWidth: 300,
      maxHeight: 380,
      builder: (_) => const _AttachSheet(),
    );
    if (rawResult == null || !context.mounted) return null;

    if (rawResult is String) {
      return NanoAttachSelection.command(rawResult);
    }

    if (rawResult is NanoAttachKind) {
      if (rawResult == NanoAttachKind.photo) {
        try {
          final photo = await camera.capturePhoto();
          if (photo == null) return null;
          return NanoAttachSelection.attachment(
            NanoAttachResult(
              kind: NanoAttachKind.photo,
              path: photo.path,
              name: photo.name,
              sizeBytes: photo.sizeBytes,
            ),
          );
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('No se pudo abrir la cámara: $e')),
            );
          }
          return null;
        }
      }
      // Proyecto completo: el selector de carpetas solo existe en escritorio.
      if (rawResult == NanoAttachKind.folder) {
        try {
          final directory = await FilePicker.getDirectoryPath();
          final trimmed = directory?.trim() ?? '';
          if (trimmed.isEmpty) return null;
          final parts = trimmed
              .split(RegExp(r'[\\/]'))
              .where((part) => part.isNotEmpty)
              .toList(growable: false);
          final name = parts.isEmpty ? 'Proyecto' : parts.last;
          return NanoAttachSelection.attachment(
            NanoAttachResult(
              kind: NanoAttachKind.folder,
              path: trimmed,
              name: name,
              sizeBytes: 0,
            ),
          );
        } catch (_) {
          return null;
        }
      }
      final type = switch (rawResult) {
        NanoAttachKind.photo || NanoAttachKind.gallery => FileType.image,
        NanoAttachKind.video => FileType.video,
        NanoAttachKind.audio => FileType.audio,
        NanoAttachKind.document || NanoAttachKind.folder => FileType.any,
      };
      try {
        final result = await FilePicker.pickFiles(type: type, withData: false);
        final file = result?.files.single;
        if (file == null || file.path == null) return null;
        final sizeBytes = await File(file.path!).length();
        return NanoAttachSelection.attachment(
          NanoAttachResult(
            kind: rawResult,
            path: file.path!,
            name: file.name,
            sizeBytes: sizeBytes,
          ),
        );
      } catch (_) {
        return null;
      }
    }

    return null;
  }
}
