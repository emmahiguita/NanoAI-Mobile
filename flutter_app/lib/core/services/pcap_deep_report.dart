// pcap_deep_report.dart — Modelo y presentación del análisis profundo de pcap.
// QUÉ HACE: Contiene el resumen estructurado y su render de texto.
// POR QUÉ EXISTE: Separa el modelo del motor para respetar el límite de 199 líneas.
library;

/// Resumen estructurado de una captura pcap.
class PcapDeepReport {
  final int packets;
  final int bytes;
  final int arp;
  final int tcp;
  final int udp;
  final int icmp;
  final int ipv6;
  final List<MapEntry<String, int>> talkers;
  final List<MapEntry<String, int>> dns;
  final List<MapEntry<String, int>> sni;
  final List<MapEntry<String, int>> http;
  final List<String> arpAlerts;
  final List<String> cleartextAlerts;
  final List<MapEntry<String, int>> appComments;
  final String? error;

  const PcapDeepReport({
    required this.packets,
    required this.bytes,
    required this.arp,
    required this.tcp,
    required this.udp,
    required this.icmp,
    required this.ipv6,
    required this.talkers,
    required this.dns,
    required this.sni,
    required this.http,
    required this.arpAlerts,
    this.cleartextAlerts = const [],
    this.appComments = const [],
    this.error,
  });

  /// Reporte legible listo para terminal o bot.
  String toText() {
    if (error != null) return 'PCAP: $error';
    final b = StringBuffer()
      ..writeln('=== ANÁLISIS PROFUNDO PCAP ===')
      ..writeln('Paquetes: $packets · Bytes: $bytes · TCP: $tcp · UDP: $udp '
          '· ICMP: $icmp · IPv6: $ipv6 · ARP: $arp');
    _section(b, 'Top talkers (origen)', talkers);
    _section(b, 'Consultas DNS', dns);
    _section(b, 'SNI TLS', sni);
    _section(b, 'Hosts HTTP', http);
    if (appComments.isNotEmpty) {
      _section(b, 'Atribución PCAPNG (App/Comentarios)', appComments);
    }
    if (http.isNotEmpty) {
      b.writeln('\n[WARN] Tráfico HTTP sin cifrar (en claro) detectado en ${http.length} host(s): '
          'verifica que no viajen credenciales o tokens sin TLS.');
    }
    if (cleartextAlerts.isNotEmpty) {
      b.writeln('\n=== ALERTAS DE CREDENCIALES / TOKENS EN TEXTO CLARO ===');
      for (final alert in cleartextAlerts) {
        b.writeln('- [CRITICAL] $alert');
      }
    }
    b.writeln('\nAlertas de identidad ARP (indicador, no prueba):');
    if (arpAlerts.isEmpty) {
      b.writeln('- (sin cambios)');
    } else {
      for (final alert in arpAlerts) {
        b.writeln('- [WARN] $alert');
      }
    }
    return b.toString().trim();
  }

  static void _section(
    StringBuffer b,
    String title,
    List<MapEntry<String, int>> items,
  ) {
    b.writeln('\n$title:');
    if (items.isEmpty) {
      b.writeln('- (sin datos)');
      return;
    }
    for (final e in items) {
      b.writeln('- ${e.key}: ${e.value}');
    }
  }
}
