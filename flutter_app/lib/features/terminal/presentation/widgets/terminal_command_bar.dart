import 'package:flutter/material.dart';

/// Barra de comandos inferior del Terminal con menú profesional organizado en
/// español para abrir el Centro de Control de Antigravity CLI, iniciar sesión,
/// cambiar de cuenta, cerrar sesión, abrir la biblioteca Noar y paquetes Linux.
class TerminalCommandBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmit;
  final VoidCallback onInstallPackages;
  final bool directInput;
  final VoidCallback onToggleDirect;
  final VoidCallback onOpenLibrary;
  final VoidCallback? onOpenAgyPanel;

  const TerminalCommandBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.onInstallPackages,
    required this.directInput,
    required this.onToggleDirect,
    required this.onOpenLibrary,
    this.onOpenAgyPanel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final hasText = value.text.trim().isNotEmpty;
            return Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autocorrect: false,
                    textInputAction: TextInputAction.send,
                    onSubmitted: onSubmit,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Escribe en español o pega código OAuth…',
                      prefixIcon: const Icon(Icons.chevron_right_rounded),
                      suffixIcon: hasText
                          ? IconButton(
                              tooltip: 'Limpiar texto',
                              onPressed: controller.clear,
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Ejecutar comando o enviar Enter',
                  onPressed: () => onSubmit(controller.text),
                  icon: Icon(
                    Icons.arrow_upward_rounded,
                    color: hasText ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Menú de opciones del terminal',
                  onSelected: (action) {
                    switch (action) {
                      case 'agy_panel':
                        onOpenAgyPanel?.call();
                      case 'saved':
                        onOpenLibrary();
                      case 'pkg':
                        onInstallPackages();
                      case 'direct':
                        onToggleDirect();
                      default:
                        onSubmit(action);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem<String>(
                      value: 'agy_panel',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.smart_toy_rounded),
                        title: Text('Centro de Control Antigravity'),
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'agy',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.play_arrow_rounded),
                        title: Text('Iniciar Antigravity en Español'),
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'agy cambiar-cuenta',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.switch_account_rounded),
                        title: Text('Cambiar cuenta de Google'),
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'agy cerrar-sesion',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.logout_rounded),
                        title: Text('Cerrar sesión de Antigravity'),
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'saved',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.bookmarks_outlined),
                        title: Text('Comandos guardados (Noar)'),
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'pkg',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.inventory_2_outlined),
                        title: Text('Gestor de paquetes Linux'),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'direct',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.keyboard_outlined),
                        title: Text(
                          directInput
                              ? 'Desactivar entrada directa'
                              : 'Activar entrada directa',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
