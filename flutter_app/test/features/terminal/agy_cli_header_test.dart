import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/terminal/presentation/widgets/agy_cli_header.dart';

void main() {
  testWidgets('muestra una única identidad visual real del CLI', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox(width: 420, child: AgyCliHeader())),
      ),
    );

    expect(find.text('Nano Antigravity CLI'), findsOneWidget);
    expect(find.text('1.6.0-nano'), findsOneWidget);
    expect(find.text('PTY real · Nano Runtime activo'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });
}
