import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../engine/messaging/conversation_memory.dart';
import 'notification_history_provider.dart';
import 'outbound_history_reconciliation.dart';

/// Vista estilizada de mensajes de historial de notificaciones Android estilo iOS (< 160 líneas).
class NotificationHistoryView extends ConsumerStatefulWidget {
  const NotificationHistoryView({
    super.key,
    required this.historyId,
    required this.bubble,
    this.fallback = const [],
  });

  final String historyId;
  final Widget Function(ConversationMemoryEntry entry) bubble;
  final List<ConversationMemoryEntry> fallback;

  @override
  ConsumerState<NotificationHistoryView> createState() =>
      _NotificationHistoryViewState();
}

class _NotificationHistoryViewState
    extends ConsumerState<NotificationHistoryView> {
  final Map<String, Map<String, dynamic>> _rows = {};
  bool _busy = false;
  bool _hasMore = false;
  bool _refreshPending = false;
  bool _failed = false;
  bool _retryOlder = false;
  int _generation = 0;
  Map<String, dynamic>? _cursor;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(NotificationHistoryView old) {
    super.didUpdateWidget(old);
    if (old.historyId != widget.historyId) {
      _generation++;
      _debounce?.cancel();
      _rows.clear();
      _cursor = null;
      _busy = _hasMore = _refreshPending = _failed = false;
      _read();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _scheduleRefresh() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _read();
    });
  }

  /// Conserva el cursor de páginas anteriores al refrescar los mensajes nuevos.
  /// Los resultados de otro chat se descartan aunque terminen después del cambio.
  Future<void> _read({bool older = false}) async {
    if (_busy) {
      if (!older) _refreshPending = true;
      return;
    }
    if (older && (!_hasMore || _cursor == null)) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final result = await ref
          .read(notificationHistoryClientProvider)
          .page(widget.historyId, before: older ? _cursor : null);
      if (!mounted || generation != _generation) return;
      setState(() {
        final overlaps = result.rows.any(
          (row) => _rows.containsKey(row['eventId']),
        );
        // Un lote nuevo sin cruce obliga a reconstruir la ventana sin saltos.
        if (!older && !overlaps) _rows.clear();
        for (final row in result.rows) {
          _rows[row['eventId'] as String] = row;
        }
        if (older || !overlaps) {
          _cursor = result.rows.isEmpty ? null : result.rows.last;
          _hasMore = result.hasMore && _cursor != null;
        }
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _failed = true;
          _retryOlder = older;
        });
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
        if (_refreshPending) {
          _refreshPending = false;
          _scheduleRefresh();
        }
      }
    }
  }

  List<Map<String, dynamic>> _ordered() => _rows.values.toList()
    ..sort((a, b) {
      final time = (b['atMs'] as num).compareTo(a['atMs'] as num);
      return time != 0 ? time : '${b['eventId']}'.compareTo('${a['eventId']}');
    });

  ConversationMemoryEntry _entry(Map<String, dynamic> row) =>
      ConversationMemoryEntry(
        eventId: '${row['eventId']}',
        text: '${row['body']}',
        sender: '${row['sender']}',
        atMs: (row['atMs'] as num).toInt(),
        kind: row['isSelf'] == true
            ? ConversationMemoryEntryKind.outboundObservedManual
            : ConversationMemoryEntryKind.inbound,
      );

  /// Fusiona la evidencia local con SQLite sin equiparar despacho a entrega.
  List<ConversationMemoryEntry> _entries() {
    final captured = _ordered().map(_entry).toList();
    final entries = OutboundHistoryReconciliation.collapse([
      ...captured,
      for (final entry in widget.fallback)
        if (captured.isEmpty ||
            OutboundHistoryReconciliation.isProvisional(entry.kind))
          entry,
    ]);
    return entries..sort((a, b) {
      final time = b.atMs.compareTo(a.atMs);
      return time != 0 ? time : b.eventId.compareTo(a.eventId);
    });
  }

  /// Etiqueta los estados que todavía requieren confirmación del proveedor.
  Widget _bubble(ConversationMemoryEntry entry) {
    final status = switch (entry.kind) {
      ConversationMemoryEntryKind.outboundDispatched =>
        'Despachado · envío sin confirmar',
      ConversationMemoryEntryKind.effectUnknown => 'Resultado desconocido',
      _ => null,
    };
    if (status == null) return widget.bubble(entry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        widget.bubble(entry),
        Text(status, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  /// Permite recorrer el historial guardado y reintentar errores de lectura.
  @override
  Widget build(BuildContext context) {
    ref.listen(
      notificationHistoryEventsProvider,
      (_, __) => _scheduleRefresh(),
    );
    final entries = _entries();
    final showAction = _busy || _failed || _hasMore;
    if (entries.isEmpty && !showAction) {
      return const Center(child: Text('Sin mensajes previos'));
    }
    return ListView.builder(
      reverse: entries.isNotEmpty,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      itemCount: entries.length + (showAction ? 1 : 0),
      itemBuilder: (_, index) {
        if (index < entries.length) return _bubble(entries[index]);
        if (_busy) return const LinearProgressIndicator();
        return TextButton(
          onPressed: () => _read(older: _failed ? _retryOlder : true),
          child: Text(
            _failed
                ? 'Error de lectura · Reintentar'
                : 'Cargar mensajes anteriores',
          ),
        );
      },
    );
  }
}
