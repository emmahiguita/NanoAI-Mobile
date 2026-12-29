// browser_connection_dialog.dart — Inspector real de conexión TLS, escudos y cookies del sitio.
// QUÉ HACE: Muestra el protocolo real, los datos del certificado X.509/TLS obtenido desde
//   `InAppWebViewController.getCertificate()`, el estado de los escudos y permite borrar cookies.
// CÓMO FUNCIONA: Consulta el certificado nativo del WebView de forma asíncrona al abrirse
//   y delega los bloques visuales del certificado a `browser_connection_cert_section.part.dart`.
// POR QUÉ EXISTE: Reemplaza el aviso estático previo por diagnóstico real de conexión (< 199 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_dialog_helper.dart';

part 'browser_connection_cert_section.part.dart';

class BrowserConnectionDialog {
  const BrowserConnectionDialog._();

  /// Abre el diálogo de seguridad de conexión con inspección real del certificado TLS.
  static Future<void> show(
    BuildContext context,
    BrowserTabModel tab, {
    InAppWebViewController? controller,
  }) => showDialog<void>(
    context: context,
    builder: (_) => _ConnectionInfoDialog(tab: tab, controller: controller),
  );
}

class _ConnectionInfoDialog extends ConsumerStatefulWidget {
  const _ConnectionInfoDialog({required this.tab, this.controller});

  final BrowserTabModel tab;
  final InAppWebViewController? controller;

  @override
  ConsumerState<_ConnectionInfoDialog> createState() =>
      _ConnectionInfoDialogState();
}

class _ConnectionInfoDialogState extends ConsumerState<_ConnectionInfoDialog> {
  SslCertificate? _cert;
  bool _loadingCert = false;
  bool _clearingCookies = false;

  Uri? get _uri => Uri.tryParse(widget.tab.url);
  String get _scheme => (_uri?.scheme ?? '').toLowerCase();
  bool get _isHttpLike => _scheme == 'https' || _scheme == 'http';

  @override
  void initState() {
    super.initState();
    if (_scheme == 'https' && widget.controller != null) {
      _loadCertificate();
    }
  }

  /// Obtiene el certificado TLS activo directamente desde el motor WebView.
  Future<void> _loadCertificate() async {
    setState(() => _loadingCert = true);
    SslCertificate? cert;
    try {
      cert = await widget.controller?.getCertificate();
    } catch (_) {
      cert = null;
    }
    if (!mounted) return;
    setState(() {
      _cert = cert;
      _loadingCert = false;
    });
  }

  /// Elimina las cookies del sitio respetando el aislamiento de perfiles MULTI_PROFILE.
  Future<void> _clearSiteCookies() async {
    if (!_isHttpLike || _clearingCookies) return;
    setState(() => _clearingCookies = true);
    try {
      if (widget.tab.hasIsolatedProfile) {
        await const BrowserWebCompatibilityBridge().clearProfileCookies(
          widget.tab.profileId,
        );
      } else {
        await CookieManager.instance().deleteCookies(
          url: WebUri(widget.tab.url),
          domain: _uri?.host.isNotEmpty == true ? _uri!.host : null,
        );
      }
      if (mounted) {
        BrowserDialogHelper.showFeedback(
          context,
          'Cookies eliminadas para ${_uri?.host ?? 'este sitio'}',
        );
      }
    } catch (_) {
      if (mounted) {
        BrowserDialogHelper.showFeedback(
          context,
          'No se pudieron eliminar las cookies del sitio',
        );
      }
    } finally {
      if (mounted) setState(() => _clearingCookies = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final schemeColors = theme.colorScheme;
    final shieldInfo = ref.watch(
      browserPrivacyShieldProvider.select(
        (s) => (active: s.isEffectiveForUrl(widget.tab.url), level: s.shieldLevel.name, c3p: s.blockThirdPartyCookies, httpsUp: s.httpsUpgradeEnabled),
      ),
    );
    final isHttps = _scheme == 'https';
    final statusColor = isHttps
        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF047857))
        : (_scheme == 'http' ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309)) : schemeColors.primary);

    return AlertDialog(
      scrollable: true,
      title: _buildConnectionTitle(
        isHttps: isHttps,
        scheme: _scheme,
        statusColor: statusColor,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isHttps
                ? 'Conexión cifrada (HTTPS)'
                : (_scheme == 'http'
                      ? 'Conexión no cifrada (HTTP)'
                      : 'Esquema $_scheme'),
            style: TextStyle(fontWeight: FontWeight.w700, color: statusColor),
          ),
          const SizedBox(height: 6),
          SelectableText(
            widget.tab.url,
            style: TextStyle(fontSize: 12, color: schemeColors.onSurfaceVariant),
          ),
          const Divider(height: 20),
          if (isHttps)
            ..._buildCertSection(
              colors: schemeColors,
              loadingCert: _loadingCert,
              cert: _cert,
            ),
          if (_scheme == 'http')
            const Text(
              'El tráfico HTTP viaja sin cifrado TLS. Evita introducir contraseñas o datos bancarios.',
              style: TextStyle(fontSize: 13),
            ),
          const SizedBox(height: 10),
          _connInfoRow('Escudo Nano', shieldInfo.active ? 'Activo (${shieldInfo.level})' : 'Pausado en este sitio'),
          _connInfoRow('Cookies 3P', shieldInfo.c3p ? 'Bloqueadas' : 'Permitidas'),
          _connInfoRow('HTTPS-First', shieldInfo.httpsUp ? 'Activado' : 'Desactivado'),
          _connInfoRow('Sesión', widget.tab.hasIsolatedProfile ? 'Aislada / Privada' : 'Perfil estándar'),
          if (widget.tab.hasError) ...[
            const SizedBox(height: 10),
            Text(
              'La página reportó un error de carga'
              '${widget.tab.errorMessage != null ? ': ${widget.tab.errorMessage}' : '.'}',
              style: TextStyle(fontSize: 12.5, color: schemeColors.error),
            ),
          ],
        ],
      ),
      actions: [
        if (_isHttpLike)
          TextButton(
            onPressed: _clearingCookies ? null : _clearSiteCookies,
            child: Text(_clearingCookies ? 'Borrando…' : 'Borrar cookies del sitio'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
