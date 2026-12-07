import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/projects/project_indexer.dart';
import 'package:nanoai/core/projects/project_record.dart';
import 'package:nanoai/core/projects/repo_auditor.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ProjectIndexer + RepoAuditor', () {
    late Directory temp;
    late NanoProject project;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('nano_project_test_');
      File(p.join(temp.path, 'README.md')).writeAsStringSync('# Demo\n');
      final ci = Directory(p.join(temp.path, '.github', 'workflows'))
        ..createSync(recursive: true);
      File(p.join(ci.path, 'ci.yml')).writeAsStringSync('name: ci\n');
      final libDir = Directory(p.join(temp.path, 'lib'))..createSync();
      File(p.join(libDir.path, 'main.dart')).writeAsStringSync(
        'void main() {}\n// TODO: separar capas\n',
      );
      final testDir = Directory(p.join(temp.path, 'test'))..createSync();
      File(p.join(testDir.path, 'main_test.dart')).writeAsStringSync('void main() {}\n');
      File(p.join(temp.path, 'config.json')).writeAsStringSync(
        '{"api_key":"abcdefghijklmnop1234"}\n',
      );
      project = NanoProject(
        id: 'test',
        name: 'Demo',
        rootPath: temp.path,
        stack: 'unknown',
        createdAt: DateTime.now(),
        lastOpenedAt: DateTime.now(),
      );
    });

    tearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    test('indexa archivos, stack y archivos clave', () async {
      final index = await const ProjectIndexer().index(temp.path);
      expect(index.fileCount, greaterThanOrEqualTo(5));
      expect(index.keyFiles, contains('README.md'));
      expect(index.stack, 'flutter');
    });

    test('audita TODO y posible secreto sin revelar el valor', () async {
      final index = await const ProjectIndexer().index(temp.path);
      final report = await const RepoAuditor().audit(project, index);
      expect(report.findings.any((f) => f.kind == 'TODO'), isTrue);
      expect(report.findings.any((f) => f.kind == 'posible API key'), isTrue);
      expect(report.score, lessThan(100));
      expect(report.toMarkdown(), isNot(contains('abcdefghijklmnop1234')));
    });
  });
}
