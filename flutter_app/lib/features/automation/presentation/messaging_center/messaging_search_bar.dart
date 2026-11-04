import 'package:nanoai/core/widgets/nano_search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/messaging_platform.dart';
import 'messaging_center_providers.dart';

/// Búsqueda iOS estable: una sola superficie, sin saltos ni controles flotantes.
class MessagingSearchBar extends ConsumerStatefulWidget {
  const MessagingSearchBar({super.key, this.hintText});

  /// Texto guía opcional para adaptar el buscador al contexto (conversaciones o contactos).
  final String? hintText;

  @override
  ConsumerState<MessagingSearchBar> createState() => _MessagingSearchBarState();
}

class _MessagingSearchBarState extends ConsumerState<MessagingSearchBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(messagingSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  /// Reutiliza la superficie compartida y conserva la consulta del Centro de Mensajes.
  Widget build(BuildContext context) {
    final isContacts =
        ref.watch(selectedCategoryTabProvider) ==
        MessagingCategoryFilter.contacts;
    ref.listen(messagingSearchQueryProvider, (_, query) {
      if (_controller.text == query) return;
      _controller.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
    });
    return NanoSearchField(
      controller: _controller,
      compact: true,
      outlined: false,
      hint:
          widget.hintText ??
          (isContacts ? 'Buscar por nombre o número' : 'Buscar conversaciones'),
      onChanged: (value) =>
          ref.read(messagingSearchQueryProvider.notifier).state = value,
    );
  }
}
