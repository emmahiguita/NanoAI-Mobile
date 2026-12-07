import 'dart:convert';
import 'dart:io';

// La CLI debe funcionar en un checkout limpio con solo Dart, sin pub get.
// ignore: avoid_relative_lib_imports
import '../lib/features/automation/engine/bot/bot_secret_scanner.dart';

/// Ejecuta el mismo escáner que Bot Studio y emite JSON apto para CI.
/// Con una ruta local: 0 sin coincidencias, 1 con candidatos, 2 incompleto.
Future<void> main(List<String> args) async {
  if (args.length != 1 || args.single == '--help') {
    stderr.writeln('Uso: dart tool/audit_secrets.dart <archivo-o-directorio>');
    exitCode = args.length == 1 ? 0 : 64;
    return;
  }
  final report = await BotSecretScanner.scan(args.single);
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(report.toJson()));
  exitCode = report.exitStatus;
}
