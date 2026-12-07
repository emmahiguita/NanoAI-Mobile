import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/domain/automation_result.dart';
import 'package:nanoai/features/automation/presentation/widgets/automation_compact_status.dart';

void main() {
  Widget subject({
    required bool running,
    required AutomationResultStatus? status,
    String goal = 'Abre WhatsApp',
    String reason =
        'Aplicacion abierta por Intent: com.whatsapp. Objetivo verificado.',
  }) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 320,
        child: AutomationCompactStatus(
          goal: goal,
          running: running,
          status: status,
          reason: reason,
        ),
      ),
    ),
  );

  testWidgets(
    'presenta una apertura completada como actividad compacta sin depuracion',
    (tester) async {
      await tester.pumpWidget(
        subject(running: false, status: AutomationResultStatus.completed),
      );

      expect(find.text('WhatsApp abierto'), findsOneWidget);
      expect(find.text('Completado'), findsOneWidget);
      expect(find.text('Ver actividad'), findsOneWidget);
      expect(find.textContaining('Intent'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('muestra la evidencia tecnica solo al abrir la actividad', (
    tester,
  ) async {
    await tester.pumpWidget(
      subject(running: false, status: AutomationResultStatus.completed),
    );

    await tester.tap(find.text('Ver actividad'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Intent'), findsOneWidget);
  });
}
