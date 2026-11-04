part of 'conversation_detail_sheet.dart';

// conversation_detail_store_share.part.dart
//
// QUÉ HACE:
// Despacha productos del catálogo de la tienda hacia WhatsApp con autoenvío y retorno.
//
// CÓMO FUNCIONA:
// - Extrae foto/multimedia si es asset empaquetado o archivo en disco.
// - Formatea la ficha comercial con BusinessStoreProductActions.formatProductCaption.
// - Despacha vía WhatsAppMediaShare.shareFile (o openChat para fichas de texto) con autoenvío.
//
// POR QUÉ:
// Aplica SOLID (SRP) separando el despacho de tienda de la gestión de documentos (< 90 líneas).

extension ConversationDetailStoreShare on _ConversationDetailSheetState {
  Future<void> _shareStoreProduct(BusinessProduct product) async {
    if (!mounted || _busy) return;
    _safeSetState(() {
      _busy = true;
      _statusText = 'Preparando producto ${product.name}...';
    });
    try {
      final recipient = _verifiedAttachmentRecipient();
      if (recipient == null) {
        _safeSetState(
          () => _statusText =
              'No se pudo determinar el destinatario para ${widget.item.displayName}.',
        );
        return;
      }

      final caption = BusinessStoreProductActions.formatProductCaption(product);
      String? localMediaPath;
      final rawPath = product.imagePath?.trim() ?? '';
      if (rawPath.isNotEmpty) {
        if (rawPath.startsWith('assets/')) {
          final xf = await BusinessStoreProductActions.extractAssetToTemp(
            rawPath,
            product.id,
          );
          localMediaPath = xf?.path;
        } else if (File(rawPath).existsSync()) {
          localMediaPath = rawPath;
        }
      }

      const share = WhatsAppMediaShare();
      final returnsToNano = await share.isAccessibilityEnabled();

      if (localMediaPath != null) {
        await _shareChatAttachment(
          path: localMediaPath,
          caption: caption,
          contact: recipient.contact,
          name: recipient.name,
          kind: recipient.kind,
          verified: recipient.verified,
        );
      } else {
        final ok = await share.openChat(
          contact: recipient.contact,
          text: caption,
          packageName: widget.item.packageName,
          autoSend: true,
          expectedAlias: recipient.name,
        );
        if (ok) _recordSharedMedia('', caption);
        _safeSetState(() {
          _statusText = ok
              ? returnsToNano
                    ? 'Automatización iniciada. Nano regresará tras pulsar Enviar.'
                    : 'Ficha abierta en WhatsApp. Confirma Enviar allí para completar.'
              : 'No se pudo iniciar el envío del producto';
        });
      }
    } catch (e) {
      _safeSetState(() => _statusText = 'Error enviando producto: $e');
    } finally {
      _safeSetState(() => _busy = false);
    }
  }
}
