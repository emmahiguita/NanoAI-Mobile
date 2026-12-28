// bot_test_dialog_parts.part.dart — Cabecera y caja de entrada M3 para BotTestDialog.
part of 'bot_test_dialog.dart';

extension _BotTestDialogParts on _BotTestDialogState {
  Widget _buildHeader(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          'Probar · ${widget.bot.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      if (BotSecurityAccess.isEnabled(widget.bot))
        IconButton(
          tooltip: 'Scope autorizado y Evidencias',
          icon: const Icon(NanoIcons.shieldOutline, size: 19),
          onPressed: () => BotSecurityScopeDialog.show(context),
        ),
      IconButton(
        tooltip: 'Historial de ejecuciones',
        icon: const Icon(NanoIcons.history, size: 19),
        onPressed: () => BotExecutionHistorySheet.show(context, widget.bot),
      ),
      if (_history.isNotEmpty)
        IconButton(
          tooltip: 'Limpiar memoria (${_history.length ~/ 2} turnos)',
          icon: const Icon(NanoIcons.clean, size: 18),
          onPressed: _running ? null : _clearSession,
        ),
      IconButton(
        tooltip: 'Cerrar ventana',
        icon: const Icon(NanoIcons.close, size: 19),
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );

  Widget _buildInputBar(ColorScheme scheme) => TextField(
    controller: _inputCtrl,
    enabled: !_running,
    textInputAction: TextInputAction.send,
    onSubmitted: (_) => _runTest(),
    style: const TextStyle(fontSize: 13),
    decoration: InputDecoration(
      hintText: 'Toca un botón arriba o escribe en lenguaje natural…',
      isDense: true,
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      suffixIcon: _running
          ? IconButton(
              tooltip: 'Detener ejecución',
              onPressed: () => _activeToken?.cancel(),
              icon: Icon(NanoIcons.stop, color: scheme.error),
            )
          : IconButton(
              tooltip: 'Ejecutar prueba',
              onPressed: _runTest,
              icon: Icon(NanoIcons.play, size: 18, color: scheme.primary),
            ),
    ),
  );
}
