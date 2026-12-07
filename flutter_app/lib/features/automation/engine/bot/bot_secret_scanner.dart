import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'bot_secret_scan_report.dart';

/// Motor compartido por Studio y la CLI para auditar texto UTF-8 local.
abstract final class BotSecretScanner {
  static const _ignore = {
    '.git',
    '.dart_tool',
    '.gradle',
    'node_modules',
    'build',
  };
  static const _extensions = {
    'env',
    'dart',
    'js',
    'ts',
    'py',
    'json',
    'yaml',
    'yml',
    'kt',
    'kts',
    'java',
    'xml',
    'properties',
    'txt',
    'sh',
    'conf',
    'pem',
    'key',
    'toml',
    'md',
    'swift',
    'plist',
    'm',
    'mm',
    'c',
    'cc',
    'cpp',
    'h',
    'hpp',
    'rs',
  };
  static final _rules = {
    'AWS Access Key': RegExp(r'\bAKIA[0-9A-Z]{16}\b'),
    'Google / Firebase API Key': RegExp(r'\bAIza[0-9A-Za-z_-]{35}\b'),
    'GitHub PAT': RegExp(
      r'\b(?:ghp_[0-9A-Za-z]{36}|github_pat_[0-9A-Za-z_]{22,})\b',
    ),
    'OpenAI / Anthropic Key': RegExp(
      r'\bsk-(?:proj-|ant-)?[0-9A-Za-z_-]{24,}\b',
    ),
    'Stripe Live Key': RegExp(r'\bsk_live_[0-9A-Za-z]{24,}\b'),
    'Clave privada PEM': RegExp(
      r'-----BEGIN (?:RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----',
    ),
    'Token JWT': RegExp(
      r'\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b',
    ),
  };

  /// Recorre los archivos elegibles fuera del isolate de UI, sin seguir enlaces.
  static Future<BotSecretScanReport> scan(String path) => Isolate.run(() {
    final report = BotSecretScanReport();
    if (path.isEmpty ||
        path.contains('://') ||
        path.replaceAll('\\', '/').startsWith('//')) {
      report.skipped('Ruta local requerida');
      return report;
    }
    try {
      switch (FileSystemEntity.typeSync(path, followLinks: false)) {
        case FileSystemEntityType.file:
          _read(File(path), File(path).uri.pathSegments.last, report);
        case FileSystemEntityType.directory:
          _visit(Directory(path), '', report);
        default:
          report.skipped('Ruta inexistente, enlace o tipo no admitido');
      }
    } on FileSystemException {
      report.skipped('Ruta inaccesible');
    }
    return report;
  });

  /// Descarta dependencias antes de enumerarlas y ordena la evidencia por ruta.
  static void _visit(Directory dir, String prefix, BotSecretScanReport report) {
    try {
      final entries = dir.listSync(followLinks: false)
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final entry in entries) {
        final name = entry.path.split(Platform.pathSeparator).last;
        final relative = '$prefix$name';
        final lower = name.toLowerCase();
        if (entry is Directory) {
          if (_ignore.contains(lower)) {
            report.excludedDirectories++;
          } else {
            _visit(entry, '$relative/', report);
          }
        } else if (entry is File &&
            (lower.startsWith('.env.') ||
                (lower.contains('.') &&
                    _extensions.contains(lower.split('.').last)))) {
          _read(entry, relative, report);
        } else {
          report.outOfScope++;
        }
      }
    } on FileSystemException {
      report.skipped(prefix.isEmpty ? '.' : prefix);
    }
  }

  /// Limita la lectura por archivo y registra ubicaciones sin guardar valores.
  static void _read(File file, String relative, BotSecretScanReport report) {
    const limit = 512 * 1024;
    RandomAccessFile? handle;
    try {
      handle = file.openSync();
      final size = handle.lengthSync();
      if (size > limit) {
        report.skipped(relative, tooLarge: true);
        return;
      }
      final bytes = handle.readSync(size);
      if (bytes.length != size || size != handle.lengthSync()) {
        report.skipped(relative);
        return;
      }
      final content = utf8.decode(bytes);
      var lineNumber = 0;
      for (final line in const LineSplitter().convert(content)) {
        lineNumber++;
        for (final rule in _rules.entries) {
          for (final _ in rule.value.allMatches(line)) {
            report.found(rule.key, relative, lineNumber);
          }
        }
      }
      report.scanned++;
    } on FileSystemException {
      report.skipped(relative);
    } on FormatException {
      report.skipped(relative);
    } finally {
      handle?.closeSync();
    }
  }
}
