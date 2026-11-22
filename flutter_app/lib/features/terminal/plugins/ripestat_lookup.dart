import 'dart:convert';
import 'package:http/http.dart' as http;
import '../terminal_types.dart';

/// Consulta pública en RIPEstat (`stat.ripe.net`) para obtener ASN y prefijo BGP
/// de una dirección IP sin requerir clave ni root.
abstract final class RipestatLookup {
  static Future<void> run(
    List<String> args,
    void Function(String, Ln) out,
  ) async {
    final target = args.isEmpty ? '' : args.first.trim();
    if (target.isEmpty || !RegExp(r'^[0-9a-fA-F.:]{3,45}$').hasMatch(target)) {
      out('Uso: ipinfo <dirección-ip>  (ej: ipinfo 8.8.8.8)', Ln.info);
      return;
    }
    out('Consultando RIPEstat para $target…', Ln.info);
    final client = http.Client();
    final uri = Uri.https('stat.ripe.net', '/data/network-info/data.json', {
      'resource': target,
    });
    try {
      final resp = await client.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) {
        out('RIPEstat respondió HTTP ${resp.statusCode}.', Ln.stderr);
        return;
      }
      final body = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? const {};
      final asns = (data['asns'] as List?)?.map((e) => 'AS$e').toList() ?? const [];
      final prefix = data['prefix']?.toString() ?? 'No reportado';
      out('IP consultada: $target', Ln.success);
      out('Prefijo BGP:   $prefix', Ln.stdout);
      out('ASN(s):        ${asns.isEmpty ? 'No reportado' : asns.join(', ')}', Ln.stdout);
      out('Fuente:        stat.ripe.net', Ln.system);
    } on Object catch (e) {
      out('No se pudo consultar RIPEstat: $e', Ln.stderr);
    } finally {
      client.close();
    }
  }
}
