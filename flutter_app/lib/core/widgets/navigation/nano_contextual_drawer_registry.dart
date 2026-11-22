import 'package:flutter/widgets.dart';

typedef NanoContextualDrawerBuilder =
    Widget Function(BuildContext context, VoidCallback closeDrawer);

class NanoContextualDrawerEntry {
  const NanoContextualDrawerEntry({
    required this.owner,
    required this.routePrefix,
    required this.builder,
  });

  final Object owner;
  final String routePrefix;
  final NanoContextualDrawerBuilder builder;
}

/// Registro efímero para que una superficie especializada sustituya el menú
/// global mientras su sesión está realmente activa y visible.
class NanoContextualDrawerRegistry extends ChangeNotifier {
  NanoContextualDrawerRegistry._();

  static final instance = NanoContextualDrawerRegistry._();

  NanoContextualDrawerEntry? _entry;

  NanoContextualDrawerEntry? entryFor(String location) {
    final entry = _entry;
    return entry != null && location.startsWith(entry.routePrefix)
        ? entry
        : null;
  }

  void register(NanoContextualDrawerEntry entry) {
    _entry = entry;
    notifyListeners();
  }

  void unregister(Object owner) {
    if (!identical(_entry?.owner, owner)) return;
    _entry = null;
    notifyListeners();
  }
}
