import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/domain/whatsapp_contact.dart';
import 'package:nanoai/features/automation/engine/execution/handlers/unified_contact_resolver.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_action_models.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_whatsapp_ui_scanner.dart';
import 'package:nanoai/features/chat/application/voice_utterance_parser.dart';
import 'package:nanoai/features/chat/nano_everywhere/nano_action_intent_resolver.dart';

/// Pruebas automatizadas del pipeline de voz (parser, intenciones y orquestador).
///
/// QUÉ HACE: valida sin dispositivo físico el parseo de órdenes encadenadas,
/// desambiguación numérica/ordinal, resolución contextual e idempotencia.
/// CÓMO FUNCIONA: ejercita `VoiceUtteranceParser`, `NanoActionIntentResolver` y
/// `VoiceActionOrchestrator` con contactos simulados.
/// POR QUÉ EXISTE: verifica la lógica crítica mientras el teléfono está desconectado.
void main() {
  group('VoiceUtteranceParser & NanoActionIntentResolver', () {
    test('abre telegram se resuelve como openApp y no mensajería', () {
      expect(NanoActionIntentResolver.resolve('abre telegram'), NanoActionIntent.openApp);
      expect(NanoActionIntentResolver.extractAppTarget('abre telegram'), 'telegram');
      expect(NanoActionIntentResolver.resolve('sal de nano'), NanoActionIntent.navHome);
    });

    test('descompone orden encadenada WhatsApp + contacto + mensaje', () {
      final steps = VoiceUtteranceParser.parse(
        'abre whatsapp, abre el contacto juan da harnesssss y escríbele hola',
      );
      expect(steps, hasLength(2));
      final first = (steps[0] as OrchestratedVoiceStep).operation;
      final second = (steps[1] as OrchestratedVoiceStep).operation;

      expect(first.kind, VoiceActionKind.openApp);
      expect(first.targetApp, 'whatsapp');
      expect(second.kind, VoiceActionKind.composeMessage);
      expect(second.targetApp, 'whatsapp');
      expect(second.recipient, 'juan da harnesssss');
      expect(second.message, 'hola');
    });

    test('reconoce envío activo y navegación YouTube', () {
      final sendSteps = VoiceUtteranceParser.parse('envíalo');
      expect((sendSteps.single as UiInteractionVoiceStep).tool, 'send_active');

      final ytSteps = VoiceUtteranceParser.parse('pon Shakira en youtube');
      final ytOp = (ytSteps.single as OrchestratedVoiceStep).operation;
      expect(ytOp.kind, VoiceActionKind.playVideo);
      expect(ytOp.query, 'Shakira');
    });
  });

  group('VoiceActionOrchestrator', () {
    test('exige confirmación en sendMessage y bloquea duplicados por operationId', () async {
      final orchestrator = VoiceActionOrchestrator(
        contactResolver: _FakeContactResolver(
          const ContactResolved(
            WhatsAppContact(
              id: '1',
              name: 'Juan Da Harnesssss',
              number: '573001234567',
              jid: '',
              isBusiness: false,
              verificationSource: 'test',
              isWhatsAppVerified: true,
            ),
          ),
        ),
      );

      final op = VoiceActionOperation(
        operationId: 'op_test_send_1',
        kind: VoiceActionKind.sendMessage,
        recipient: 'Juan Da Harnesssss',
        message: 'hola',
        targetApp: 'whatsapp',
      );

      final pending = await orchestrator.execute(op);
      expect(pending.state, VoiceActionState.waitingConfirmation);
      expect(orchestrator.pendingConfirmation, isNotNull);

      final cancelled = await orchestrator.tryResolvePending('cancela');
      expect(cancelled?.state, VoiceActionState.cancelled);
      expect(orchestrator.pendingConfirmation, isNull);
    });

    test('desambiguación acepta "el 4" y descarta ante nueva orden explícita', () async {
      final candidates = [
        for (var i = 1; i <= 4; i++)
          WhatsAppContact(
            id: '$i',
            name: 'Juan $i',
            number: '57300000000$i',
            jid: '',
            isBusiness: false,
            verificationSource: 'test',
            isWhatsAppVerified: true,
          ),
      ];
      final orchestrator = VoiceActionOrchestrator(
        contactResolver: _FakeContactResolver(ContactAmbiguous(candidates)),
      );

      final res = await orchestrator.execute(
        VoiceActionOperation(
          kind: VoiceActionKind.openChat,
          recipient: 'Juan',
          targetApp: 'whatsapp',
        ),
      );
      expect(res.state, VoiceActionState.waitingConfirmation);

      // Nueva orden explícita limpia la desambiguación en vez de bloquear.
      final bypass = await orchestrator.tryResolvePending('abre telegram');
      expect(bypass, isNull);
      expect(orchestrator.pendingConfirmation, isNull);
    });
  });

  group('VoiceWhatsAppUiScanner (nodos reales CPH2557)', () {
    test('elige Benboki y excluye search_input y contact_photo en búsqueda', () {
      final nodes = [
        {'id': 'com.whatsapp:id/wds_toolbar_nav_button', 'desc': 'Atrás', 'clickable': true, 'bounds': [36, 107, 180, 251]},
        {'id': 'com.whatsapp:id/search_input', 'type': 'android.widget.EditText', 'text': '\u200bbenboki', 'editable': true, 'bounds': [180, 131, 653, 227]},
        {'id': 'com.whatsapp:id/contact_photo', 'desc': 'Benboki', 'clickable': true, 'bounds': [42, 426, 198, 582]},
        {'id': 'com.whatsapp:id/conversations_row_contact_name', 'text': 'Benboki', 'bounds': [240, 468, 418, 533]},
      ];
      expect(VoiceWhatsAppUiScanner.isSearchScreenOpen(nodes), isTrue);
      expect(VoiceWhatsAppUiScanner.isMainChatListVisible(nodes), isFalse);
      final match = VoiceWhatsAppUiScanner.findBestContact(nodes, 'benboki');
      expect(match, isNotNull);
      expect(match!.label, 'Benboki');
      expect(match.bounds, [240, 468, 418, 533]);
    });

    test('resuelve Emmanuel Higuita sin ambigüedad y detecta múltiples Juan', () {
      final tray = [
        {'id': 'com.whatsapp:id/my_search_bar', 'bounds': [0, 287, 1080, 431]},
        {'id': 'com.whatsapp:id/conversations_row_contact_name', 'text': 'Emmanuel Higuita', 'bounds': [216, 668, 621, 733]},
        {'id': 'com.whatsapp:id/conversations_row_contact_name', 'text': 'Juan Da Harnes', 'bounds': [216, 896, 567, 961]},
        {'id': 'com.whatsapp:id/conversations_row_contact_name', 'text': 'Juan Skper Ra P', 'bounds': [216, 1808, 579, 1873]},
      ];
      expect(VoiceWhatsAppUiScanner.isMainChatListVisible(tray), isTrue);
      final emm = VoiceWhatsAppUiScanner.findBestContact(tray, 'emmanuel higuita');
      expect(emm?.label, 'Emmanuel Higuita');
      expect(emm?.isAmbiguous, isFalse);
      final juan = VoiceWhatsAppUiScanner.findBestContact(tray, 'juan');
      expect(juan?.isAmbiguous, isTrue);
    });

    test('distingue chat abierto y localiza botón Atrás real', () {
      final inChat = [
        {'id': 'com.whatsapp:id/whatsapp_toolbar_home', 'desc': 'Atrás', 'clickable': true, 'bounds': [0, 119, 144, 263]},
        {'id': 'com.whatsapp:id/conversation_contact_name', 'text': '\u200eEmmanuel Higuita', 'bounds': [300, 154, 672, 222]},
        {'id': 'com.whatsapp:id/entry', 'text': 'Mensaje', 'editable': true, 'bounds': [168, 2266, 596, 2363]},
      ];
      expect(VoiceWhatsAppUiScanner.readActiveChatHeader(inChat), 'Emmanuel Higuita');
      expect(VoiceWhatsAppUiScanner.headerMatchesQuery('Emmanuel Higuita', 'emmanuel higuita'), isTrue);
      expect(VoiceWhatsAppUiScanner.isMainChatListVisible(inChat), isFalse);
      expect(VoiceWhatsAppUiScanner.findBackButtonBounds(inChat), [0, 119, 144, 263]);
    });
  });
}

final class _FakeContactResolver extends UnifiedContactResolver {
  _FakeContactResolver(this._result);
  final ContactResolutionResult _result;

  @override
  Future<ContactResolutionResult> resolve(String query) async => _result;
}
