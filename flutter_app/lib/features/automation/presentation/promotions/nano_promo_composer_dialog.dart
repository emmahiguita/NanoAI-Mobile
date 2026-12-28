// nano_promo_composer_dialog.dart — Diálogo para componer y enviar publicidad con imagen.
//
// QUÉ HACE: Permite al usuario redactar una promoción, elegir una imagen real y
// publicarla en notificaciones de Android utilizando BigPictureStyle.
//
// CÓMO FUNCIONA: Usa PlatformMultimediaPickerGateway y PromoImageBannerPreview,
// invocando NanoOwnNotificationsClient.notifyPromotionReady con imagePath.
//
// POR QUÉ: Satisface el envío de publicidad visual personalizada (< 180 líneas, SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../engine/notifications/nano_own_notifications_client.dart';
import '../multimedia_composer/nano_multimedia_picker_gateway.dart';
import 'nano_promo_composer_preview.dart';

class NanoPromoComposerDialog extends StatefulWidget {
  const NanoPromoComposerDialog({
    super.key,
    this.initialTitle = 'Nano Negocio • Oferta Especial',
    this.initialBenefit = 'Automatización con IA y catálogo para WhatsApp',
    this.initialImagePath,
  });

  final String initialTitle;
  final String initialBenefit;
  final String? initialImagePath;

  static Future<bool?> show(
    BuildContext context, {
    String initialTitle = 'Nano Negocio • Oferta Especial',
    String initialBenefit = 'Automatización con IA y catálogo para WhatsApp',
    String? initialImagePath,
  }) => showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => NanoPromoComposerDialog(
      initialTitle: initialTitle,
      initialBenefit: initialBenefit,
      initialImagePath: initialImagePath,
    ),
  );

  @override
  State<NanoPromoComposerDialog> createState() => _NanoPromoComposerDialogState();
}

class _NanoPromoComposerDialogState extends State<NanoPromoComposerDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _benefitCtrl;
  late final TextEditingController _detailsCtrl;
  String? _selectedImagePath;
  bool _isSending = false;
  final NanoMultimediaPickerGateway _picker = const PlatformMultimediaPickerGateway();

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _benefitCtrl = TextEditingController(text: widget.initialBenefit);
    _detailsCtrl = TextEditingController(text: 'Respuestas automáticas 24/7 y sincronización continua.');
    _selectedImagePath = widget.initialImagePath ?? 'assets/promo/banner_hero_cosmic.webp';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _benefitCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    HapticFeedback.lightImpact();
    final draft = await _picker.pickImage();
    if (draft?.file != null && mounted) setState(() => _selectedImagePath = draft!.file!.path);
  }

  Future<void> _capturePhoto() async {
    HapticFeedback.lightImpact();
    final draft = await _picker.capturePhoto();
    if (draft?.file != null && mounted) setState(() => _selectedImagePath = draft!.file!.path);
  }

  Future<void> _dispatch() async {
    if (_titleCtrl.text.trim().isEmpty || _benefitCtrl.text.trim().isEmpty) return;
    setState(() => _isSending = true);
    HapticFeedback.mediumImpact();

    final ok = await NanoOwnNotificationsClient.notifyPromotionReady(
      promoId: 'promo_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleCtrl.text.trim(),
      benefit: _benefitCtrl.text.trim(),
      details: _detailsCtrl.text.trim(),
      imagePath: _selectedImagePath,
      actionLabel: 'Ver oferta',
      route: '/promotions',
    );

    if (mounted) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      setState(() => _isSending = false);
      Navigator.of(context).pop(ok);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(ok ? '¡Publicidad con imagen enviada!' : 'Error al enviar notificación.'),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;

    return Dialog(
      backgroundColor: dark ? const Color(0xFF131722) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(CupertinoIcons.photo_on_rectangle, size: 20, color: Color(0xFF8B5CF6)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Enviar Publicidad con Imagen',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.textPrimary),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(CupertinoIcons.xmark, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PromoImageBannerPreview(
                selectedImagePath: _selectedImagePath,
                onPickGallery: _pickImage,
                onCapturePhoto: _capturePhoto,
              ),
              const SizedBox(height: 12),
              _field(_titleCtrl, 'Título del anuncio', 'Ej: Promo 2x1 en Catálogo'),
              const SizedBox(height: 10),
              _field(_benefitCtrl, 'Beneficio o subtítulo', 'Ej: Descuento disponible por 24 horas'),
              const SizedBox(height: 10),
              _field(_detailsCtrl, 'Detalle adicional (opcional)', 'Ej: Válido al pagar en línea', maxLines: 2),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSending ? null : _dispatch,
                icon: _isSending
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(CupertinoIcons.bell_fill, size: 17),
                label: Text(_isSending ? 'Enviando...' : 'Publicar en Notificaciones'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6D28D9),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, String hint, {int maxLines = 1}) => TextField(
    controller: ctrl,
    maxLines: maxLines,
    style: const TextStyle(fontSize: 13),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
  );
}
