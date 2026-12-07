import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/projects/project_path_policy.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ProjectPathPolicy', () {
    final root = p.join(Directory.systemTemp.path, 'nano_project_root');

    test('acepta rutas relativas dentro de la raíz', () {
      final resolved = ProjectPathPolicy.resolveInside(root, 'lib/main.dart');
      expect(resolved, p.join(root, 'lib', 'main.dart'));
    });

    test('rechaza path traversal con ..', () {
      expect(
        () => ProjectPathPolicy.resolveInside(root, '../secreto.txt'),
        throwsA(isA<ProjectPathException>()),
      );
    });

    test('rechaza una ruta absoluta fuera de la raíz', () {
      final outside = p.join(Directory.systemTemp.path, 'otro', 'x.txt');
      expect(
        () => ProjectPathPolicy.resolveInside(root, outside),
        throwsA(isA<ProjectPathException>()),
      );
    });

    test('contains distingue dentro y fuera', () {
      expect(ProjectPathPolicy.contains(root, p.join(root, 'a', 'b.dart')), isTrue);
      expect(ProjectPathPolicy.contains(root, p.join(root, '..', 'x')), isFalse);
    });
  });
}
