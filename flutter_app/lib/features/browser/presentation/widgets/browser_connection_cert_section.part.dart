// browser_connection_cert_section.part.dart — Bloques visuales del certificado TLS.
// QUÉ HACE: Formatea sujeto, emisor, vigencia y estado de expiración del certificado X.509.
// CÓMO FUNCIONA: Forma parte de `browser_connection_dialog.dart` para mantener cada archivo < 199 líneas.
// POR QUÉ EXISTE: Aplica SRP separando el renderizado del certificado del ciclo asíncrono.

part of 'browser_connection_dialog.dart';

Widget _buildConnectionTitle({
  required bool isHttps,
  required String scheme,
  required Color statusColor,
}) => Row(
  children: [
    Icon(
      isHttps
          ? CupertinoIcons.lock_shield_fill
          : (scheme == 'http'
                ? CupertinoIcons.exclamationmark_shield_fill
                : CupertinoIcons.info_circle_fill),
      color: statusColor,
      size: 22,
    ),
    const SizedBox(width: 8),
    const Expanded(child: Text('Información de conexión')),
  ],
);

String _fmtCertDate(DateTime? d) => d == null
    ? 'No disponible'
    : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _pickCertName(SslCertificateDName? dname) {
  final c = dname?.CName?.trim();
  if (c != null && c.isNotEmpty) return c;
  final o = dname?.OName?.trim();
  if (o != null && o.isNotEmpty) return o;
  final d = dname?.DName?.trim();
  if (d != null && d.isNotEmpty) return d;
  return 'No especificado';
}

List<Widget> _buildCertSection({
  required ColorScheme colors,
  required bool loadingCert,
  required SslCertificate? cert,
}) {
  if (loadingCert) {
    return const [
      Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: LinearProgressIndicator(minHeight: 2),
      ),
    ];
  }
  if (cert == null) {
    return [
      Text(
        'El motor WebView no expuso un certificado para esta vista (página local, caché o error).',
        style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
      ),
    ];
  }
  final expired = cert.validNotAfterDate != null &&
      DateTime.now().isAfter(cert.validNotAfterDate!);
  return [
    _connInfoRow('Emitido para', _pickCertName(cert.issuedTo)),
    _connInfoRow('Emisor (CA)', _pickCertName(cert.issuedBy)),
    _connInfoRow(
      'Vigencia',
      '${_fmtCertDate(cert.validNotBeforeDate)} → ${_fmtCertDate(cert.validNotAfterDate)}',
    ),
    _connInfoRow('Estado TLS', expired ? 'Expirado' : 'Vigente'),
    const Divider(height: 18),
  ];
}

Widget _connInfoRow(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 96,
        child: Text(
          '$label:',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
      Expanded(child: Text(value, style: const TextStyle(fontSize: 12.5))),
    ],
  ),
);
