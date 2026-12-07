// video_output_directory.dart — Destino visible y único para videos editados.
//
// QUÉ HACE: Resuelve `<Escritorio>/NanoAI/Video`, con la carpeta personal como
// respaldo cuando el Escritorio no existe.
// CÓMO FUNCIONA: `USERPROFILE`/`HOME` + comprobación de existencia real.
// POR QUÉ EXISTE: La pantalla y el comando de chat deben guardar en el mismo
// lugar predecible para el usuario.

import 'dart:io';

/// Devuelve (y crea) la carpeta de salida de ediciones locales.
Future<Directory> resolveVideoOutputDirectory() async {
  final home =
      Platform.environment['USERPROFILE']?.trim() ??
      Platform.environment['HOME']?.trim() ??
      Directory.systemTemp.path;
  final separator = Platform.pathSeparator;
  final desktop = Directory('$home${separator}Desktop');
  final base = await desktop.exists() ? desktop.path : home;
  final directory = Directory('$base${separator}NanoAI${separator}Video');
  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }
  return directory;
}
