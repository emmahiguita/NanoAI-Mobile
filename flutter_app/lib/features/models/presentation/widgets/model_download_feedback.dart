// model_download_feedback.dart — Avisos Glass flotantes para resultados reales de descarga.
import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_notice.dart';
import '../../domain/local_model.dart';

/// Presenta éxito, cancelación o fallo solo tras el estado final del descargador.
///
/// Reemplaza el MaterialBanner estático por [NanoNotice] para auto-descartarse,
/// mantener coherencia Liquid Glass y no obstruir la cabecera del catálogo.
abstract final class ModelDownloadFeedback {
  static void show(BuildContext context, LocalModel model) {
    final cancelled = model.error?.toLowerCase().contains('cancel') ?? false;
    final success = model.downloadState == ModelDownloadState.installed;
    final kind = success
        ? NanoNoticeKind.success
        : cancelled
        ? NanoNoticeKind.warning
        : NanoNoticeKind.error;
    final title = success
        ? 'Modelo descargado y verificado'
        : cancelled
        ? 'Descarga cancelada'
        : 'No se pudo descargar el modelo';
    final detail = success
        ? '${model.name} está listo para cargar.'
        : cancelled
        ? model.name
        : '${model.name}: ${model.error ?? 'error desconocido'}';

    NanoNotice.show(context, title: title, message: detail, kind: kind);
  }
}
