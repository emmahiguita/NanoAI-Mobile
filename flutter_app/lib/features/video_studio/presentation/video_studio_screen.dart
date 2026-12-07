// video_studio_screen.dart — Editor de video local para Nano Escritorio.
//
// QUÉ HACE: Selecciona un video real, lo inspecciona con FFprobe y ejecuta
// presets deterministas con FFmpeg, mostrando progreso y destino.
// CÓMO FUNCIONA: Todo el trabajo ocurre en este PC; la UI solo orquesta
// servicios sin shell y valida los rangos antes de tocar el archivo.
// POR QUÉ EXISTE: Primera capa de edición local verificable; los modelos
// generativos (Wan/LTX) quedan como fase posterior con pesos y GPU propios.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/media/media_library.dart';
import 'package:nanoai/core/widgets/nano_screen_shell.dart';

import '../application/video_output_directory.dart';
import '../domain/video_edit_plan.dart';
import '../infrastructure/ffmpeg_plan_builder.dart';
import '../infrastructure/video_editor_service.dart';
import '../infrastructure/video_probe.dart';
import '../infrastructure/video_toolchain.dart';

part 'video_studio_view.part.dart';
part 'video_studio_panels.part.dart';

class VideoStudioScreen extends StatefulWidget {
  const VideoStudioScreen({super.key});

  @override
  State<VideoStudioScreen> createState() => _VideoStudioScreenState();
}

class _VideoStudioScreenState extends State<VideoStudioScreen> {
  static bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  final _service = VideoEditorService();
  final _start = TextEditingController();
  final _end = TextEditingController();
  VideoToolchain? _tools;
  File? _file;
  VideoInfo? _info;
  VideoEditPreset _preset = VideoEditPreset.compress;
  bool _probing = false;
  bool _busy = false;
  double _progress = 0;
  String? _error;
  File? _output;

  @override
  void initState() {
    super.initState();
    _tools = VideoToolchain.detect();
  }

  @override
  void dispose() {
    _service.cancel();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NanoScreenShell(
    title: 'Estudio de Video',
    showBack: true,
    body: _isDesktop ? _body(context) : _unsupported(context),
  );

  /// Abre el selector nativo y valida el archivo con FFprobe.
  Future<void> _pick() async {
    final tools = _tools;
    if (tools == null) return;
    final picked = await FilePicker.pickFiles(type: FileType.video);
    final path = picked?.files.single.path;
    if (path == null) return;
    setState(() {
      _file = File(path);
      _probing = true;
      _error = null;
      _output = null;
    });
    final info = await const VideoProbe().inspect(File(path), tools);
    if (!mounted) return;
    setState(() {
      _probing = false;
      _info = info;
      _error = info == null ? 'FFprobe no pudo leer el archivo.' : null;
    });
  }

  /// Valida, construye el plan allowlisted y ejecuta FFmpeg.
  Future<void> _run() async {
    final tools = _tools;
    final file = _file;
    final info = _info;
    if (tools == null || file == null || info == null || _busy) return;
    final request = VideoEditRequest(
      preset: _preset,
      start: _seconds(_start.text),
      end: _seconds(_end.text),
    );
    final invalid = request.validate(info.duration);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    final plan = FfmpegPlanBuilder.build(
      input: file,
      info: info,
      request: request,
      outputDir: await resolveVideoOutputDirectory(),
    );
    setState(() {
      _busy = true;
      _error = null;
      _output = null;
      _progress = 0;
    });
    final result = await _service.run(
      tools: tools,
      plan: plan,
      total: info.duration,
      onProgress: (value) {
        if (mounted) setState(() => _progress = value);
      },
    );
    if (!mounted) return;
    if (result.ok && result.output != null) {
      await MediaLibrary.instance.record(
        kind: _preset.assetKind,
        path: result.output!.path,
        provider: 'ffmpeg',
        prompt: 'Estudio de Video: ${_preset.label}',
      );
      if (!mounted) return;
    }
    setState(() {
      _busy = false;
      _output = result.output;
      _error = result.cancelled ? 'Edición cancelada.' : result.error;
    });
  }

  /// Abre la carpeta del archivo resultante en el explorador del sistema.
  void _openFolder() {
    final output = _output;
    if (output == null) return;
    if (Platform.isWindows) {
      Process.run('explorer.exe', [output.parent.path]);
    } else if (Platform.isMacOS) {
      Process.run('open', [output.parent.path]);
    } else {
      Process.run('xdg-open', [output.parent.path]);
    }
  }

  Duration? _seconds(String raw) {
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null || value.isNaN) return null;
    return Duration(milliseconds: (value * 1000).round());
  }
}
