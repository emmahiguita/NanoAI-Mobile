// telegram_bot_config_dialog.dart
//
// QUÉ HACE:
// Modal Liquid Glass para conectar un bot oficial de Telegram (@BotFather),
// asignar qué agente de Bot Studio responde los chats y controlar el polling en vivo.
//
// CÓMO FUNCIONA:
// Consume [telegramBotRuntimeProvider] y [botsListProvider], valida el token contra
// `getMe` y muestra estado real de conexión, mensajes procesados y errores.
//
// POR QUÉ:
// Habilita Telegram Bot API oficial directamente desde Bot Studio y Canales sin editar código.

library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../application/bot/bot_studio_providers.dart';
import '../../application/bot/telegram_bot_providers.dart';

/// Modal de configuración para Telegram Bot API oficial (BotFather).
class TelegramBotConfigDialog extends ConsumerStatefulWidget {
  const TelegramBotConfigDialog({super.key});

  static Future<void> show(BuildContext context) => showNanoGlassWindow<void>(
    context: context,
    builder: (_) => const TelegramBotConfigDialog(),
  );

  @override
  ConsumerState<TelegramBotConfigDialog> createState() =>
      _TelegramBotConfigDialogState();
}

class _TelegramBotConfigDialogState
    extends ConsumerState<TelegramBotConfigDialog> {
  final TextEditingController _tokenCtrl = TextEditingController();
  String? _selectedBotId;
  bool _obscureToken = true;
  String? _feedback;

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _onConnect(String botId) async {
    setState(() => _feedback = null);
    final err = await ref
        .read(telegramBotRuntimeProvider.notifier)
        .saveAndVerify(
          token: _tokenCtrl.text,
          assignedBotId: botId,
          autoStart: true,
        );
    if (!mounted) return;
    if (err == null) {
      _tokenCtrl.clear();
      setState(() => _feedback = 'Conectado y escuchando mensajes en vivo.');
    } else {
      setState(() => _feedback = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final insets = MediaQuery.of(context).viewInsets;
    final tg = ref.watch(telegramBotRuntimeProvider);
    final bots = ref.watch(botsListProvider).valueOrNull ?? const [];
    final effectiveBotId = _selectedBotId ??
        (bots.any((b) => b.id == tg.assignedBotId)
            ? tg.assignedBotId
            : (bots.isNotEmpty ? bots.first.id : 'bot_personal_default'));

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, insets.bottom + 16),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.send_rounded, size: 19, color: Color(0xFF24A1DE)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Telegram Bot API (BotFather)',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(
              tg.configured
                  ? 'Bot conectado: ${tg.botUsername} · ${tg.running ? "Escuchando" : "Pausado"} · ${tg.processedCount} resp.'
                  : 'Crea un bot en @BotFather, pega el token y asígnalo a un agente de Bot Studio.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tokenCtrl,
              obscureText: _obscureToken,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: tg.configured
                    ? 'Nuevo token (opcional para reemplazar)'
                    : 'Token de @BotFather',
                hintText: '123456789:AAH...',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureToken
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscureToken = !_obscureToken),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (bots.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: effectiveBotId,
                isDense: true,
                decoration: InputDecoration(
                  labelText: 'Agente que responde en Telegram',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: [
                  for (final b in bots)
                    DropdownMenuItem(value: b.id, child: Text(b.name)),
                ],
                onChanged: (v) => setState(() => _selectedBotId = v),
              ),
            if (tg.configured) ...[
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Polling activo', style: TextStyle(fontSize: 13)),
                subtitle: Text(
                  tg.running ? 'Recibiendo mensajes por HTTPS' : 'Detenido',
                  style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
                value: tg.running,
                onChanged: (v) => ref
                    .read(telegramBotRuntimeProvider.notifier)
                    .setPollingEnabled(v),
              ),
            ],
            if (_feedback != null || tg.lastError != null) ...[
              const SizedBox(height: 6),
              Text(
                _feedback ?? tg.lastError!,
                style: TextStyle(
                  fontSize: 11.5,
                  color: tg.lastError != null ? scheme.error : scheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (tg.configured)
                  TextButton(
                    onPressed: tg.loading
                        ? null
                        : () => ref
                            .read(telegramBotRuntimeProvider.notifier)
                            .disconnect(),
                    child: const Text('Desconectar'),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: tg.loading ? null : () => _onConnect(effectiveBotId),
                  icon: tg.loading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.link_rounded, size: 17),
                  label: Text(tg.configured ? 'Guardar y Reconectar' : 'Conectar Bot'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
