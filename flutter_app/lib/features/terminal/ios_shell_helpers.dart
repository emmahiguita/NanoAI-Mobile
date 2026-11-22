import 'dart:convert';
import 'dart:io';

import 'terminal_types.dart';

/// Utilidades de red y parsing POSIX para [IosShellInterpreter] (< 65 líneas).
class IosShellHelpers {
  const IosShellHelpers._();

  static Future<void> runCurl(
    List<String> args,
    void Function(String, Ln) emit,
  ) async {
    final urlStr = args.firstWhere(
      (a) => a.startsWith('http://') || a.startsWith('https://'),
      orElse: () => '',
    );
    if (urlStr.isEmpty) {
      emit('curl: falta URL https://...', Ln.stderr);
      return;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(Uri.parse(urlStr));
      final res = await req.close();
      final body = await utf8.decodeStream(res);
      emit(body.length > 4000 ? '${body.substring(0, 4000)}...' : body, Ln.stdout);
    } catch (e) {
      emit('curl: error — $e', Ln.stderr);
    } finally {
      client.close(force: true);
    }
  }

  static List<String> splitTopLevel(String input, List<String> ops) {
    final result = <String>[];
    var buf = StringBuffer();
    var inSingle = false;
    var inDouble = false;
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (ch == "'" && !inDouble) inSingle = !inSingle;
      if (ch == '"' && !inSingle) inDouble = !inDouble;
      if (!inSingle && !inDouble) {
        String? matched;
        for (final op in ops) {
          if (input.startsWith(op, i)) {
            matched = op;
            break;
          }
        }
        if (matched != null) {
          result.add(buf.toString());
          buf = StringBuffer();
          i += matched.length - 1;
          continue;
        }
      }
      buf.write(ch);
    }
    result.add(buf.toString());
    return result;
  }
}
