import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/application/whatsapp_contacts_provider.dart';
import 'package:nanoai/features/automation/presentation/messaging_center/messaging_center_providers.dart';
import 'package:nanoai/features/automation/presentation/messaging_center/messaging_filter_chips.dart';

void main() {
  // Reproduce la ausencia del canal de Contactos en el IPA anterior.
  testWidgets('Mantiene los filtros si falla el canal de contactos', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactsPermissionProvider.overrideWith(
            (ref) async => throw MissingPluginException('Contactos'),
          ),
          pendingRepliesCountProvider.overrideWithValue(0),
          categoryCountsProvider.overrideWithValue(const {}),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const Scaffold(body: MessagingFilterChips()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    expect(find.byTooltip('Más filtros'), findsOneWidget);
  });
}
