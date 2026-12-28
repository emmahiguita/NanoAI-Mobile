part of 'messaging_conversation_actions_sheet.dart';

/// Superficie del menú de opciones para una conversación.
/// Integrado armónicamente con [showNanoGlassWindow] sin duplicar contenedores ni marcos.
class _ConversationActionsMenu extends StatelessWidget {
  const _ConversationActionsMenu({
    required this.item,
    required this.active,
    required this.archived,
    required this.agent,
    required this.target,
  });

  final ConversationSummaryItem item;
  final bool active, archived;
  final ConversationAgentId agent, target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: size.height * (isLandscape ? 0.85 : 0.75),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                item.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            _action(
              context,
              Icons.add_shopping_cart_rounded,
              'Crear pedido para este cliente',
              'Abre Nuevo pedido precargado en Nano Negocio.',
              _ConversationAction.createOrder,
            ),
            _action(
              context,
              null,
              active ? 'Pausar Nano en este chat' : 'Activar Nano en este chat',
              active
                  ? 'El control queda en tus manos.'
                  : 'Devuelve el control al agente asignado.',
              _ConversationAction.toggleBot,
              leading: MessagingChatAgentIcon(active: active),
            ),
            _action(
              context,
              archived ? Icons.unarchive_rounded : Icons.archive_rounded,
              archived ? 'Desarchivar en Nano' : 'Archivar en Nano',
              'Solo organiza la lista local.',
              archived
                  ? _ConversationAction.unarchive
                  : _ConversationAction.archive,
            ),
            ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 20),
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(
                'Agente y datos locales',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              expansionAnimationStyle: MediaQuery.disableAnimationsOf(context)
                  ? AnimationStyle.noAnimation
                  : null,
              children: [
                _action(
                  context,
                  Icons.swap_horiz_rounded,
                  'Agente: ${agent.displayName}',
                  'Cambiar a ${target.displayName}',
                  _ConversationAction.transferAgent,
                ),
                _action(
                  context,
                  Icons.cleaning_services_rounded,
                  'Limpiar memoria de Nano',
                  'Pausa el agente y borra su contexto local.',
                  _ConversationAction.clearMemory,
                ),
                _action(
                  context,
                  Icons.delete_outline_rounded,
                  'Quitar del centro de Nano',
                  'Pausa y oculta este chat. No borra WhatsApp.',
                  _ConversationAction.remove,
                  destructive: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ListTile hereda tipografía y objetivos táctiles Material, sin alturas rígidas.
  Widget _action(
    BuildContext context,
    IconData? icon,
    String title,
    String subtitle,
    _ConversationAction action, {
    bool destructive = false,
    Widget? leading,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading:
          leading ??
          Icon(
            icon,
            size: 20,
            color: destructive ? scheme.error : scheme.onSurfaceVariant,
          ),
      titleTextStyle: Theme.of(context).textTheme.titleSmall,
      subtitleTextStyle: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: () => Navigator.of(context).pop(action),
    );
  }
}
