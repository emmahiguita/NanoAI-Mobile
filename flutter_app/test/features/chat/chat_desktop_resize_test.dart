import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/chat/presentation/widgets/chat_desktop_scroll_physics.dart';

/// Redimensiona un historial con texto que cambia de altura y un editor fijo.
void main() {
  testWidgets('Al dividir, conserva el final o la posición de lectura', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final width = ValueNotifier<double>(750);
    addTearDown(width.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<double>(
            valueListenable: width,
            builder: (_, available, _) => SizedBox(
              width: available,
              child: Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      controller: controller,
                      physics: const ChatDesktopScrollPhysics(),
                      itemCount: 24,
                      itemBuilder: (_, index) => Text(
                        'Mensaje $index ${'Texto que ocupa varias líneas. ' * 12}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 52, child: Text('Mensaje a Nano')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final wideEnd = controller.position.maxScrollExtent;
    for (final panelWidth in [550.0, 475.0, 360.0, 620.0]) {
      width.value = panelWidth;
      await tester.pumpAndSettle();
      expect(controller.position.extentAfter, closeTo(0, 0.5));
    }
    expect(controller.position.maxScrollExtent, greaterThan(wideEnd));
    controller.jumpTo(120);
    await tester.pumpAndSettle();
    final viewport = tester.getRect(find.byType(ListView));
    Set<String> visibleMessages() => {
      for (final text in tester.widgetList<Text>(
        find.textContaining('Texto que'),
      ))
        if (tester.getRect(find.text(text.data!)).overlaps(viewport))
          text.data!,
    };
    final reading = visibleMessages();
    expect(reading, isNotEmpty);
    width.value = 400;
    await tester.pumpAndSettle();
    // El texto ocupa más líneas y cambia el píxel; el mensaje sigue a la vista.
    expect(visibleMessages().intersection(reading), isNotEmpty);
    expect(controller.position.extentAfter, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
