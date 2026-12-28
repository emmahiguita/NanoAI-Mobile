import 'dart:async';
import 'package:flutter/material.dart';
import '../../application/whatsapp_media_catalog_client.dart';
import 'whatsapp_media_library_tile.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

part 'whatsapp_media_statuses_banner.part.dart';

/// Biblioteca separada de mensajes: un archivo encontrado no prueba su chat.
class WhatsAppMediaLibrary extends StatefulWidget {
  final String? initialKind;
  const WhatsAppMediaLibrary({super.key, this.initialKind});
  static Future<void> show(BuildContext context, {String? initialKind}) =>
      showNanoGlassWindow<void>(
        context: context,
        useRootNavigator: true,
        chrome: NanoWindowChrome.contentOwned,
        builder: (_) => FractionallySizedBox(
          heightFactor: .9,
          child: WhatsAppMediaLibrary(initialKind: initialKind),
        ),
      );
  @override
  State<WhatsAppMediaLibrary> createState() => _WhatsAppMediaLibraryState();
}

class _WhatsAppMediaLibraryState extends State<WhatsAppMediaLibrary> {
  final _client = WhatsAppMediaCatalogClient();
  final _rows = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> _statusRows = const [];
  bool _hasStatusPerm = false;
  late String? _kindFilter = widget.initialKind;
  bool _indexing = false, _reading = false, _more = false;
  bool _reload = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Primero lee SQLite; la enumeración incremental no bloquea la primera pintura.
    unawaited(_read());
    unawaited(_sync());
    unawaited(_loadStatuses());
  }

  Future<void> _loadStatuses() async {
    try {
      final res = await _client.listStatuses();
      if (!mounted) return;
      final list = (res['rows'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      setState(() {
        _hasStatusPerm = res['hasPermission'] == true;
        _statusRows = list;
      });
    } catch (_) {}
  }

  Future<void> _authorizeStatuses(bool business) async {
    final ok = await _client.requestStatusesAccess(business: business);
    if (ok && mounted) await _loadStatuses();
  }

  /// Solo existe durante esta biblioteca. Cerrar impide solicitar el siguiente lote.
  Future<void> _sync() async {
    if (_indexing) return;
    setState(() {
      _indexing = true;
      _error = null;
    });
    _client.clearThumbnails();
    try {
      Map<String, dynamic> result;
      do {
        result = await _client.scan();
        if (!mounted) return;
        await _read();
        // Cede entre lotes; no encola todo el almacenamiento de una vez.
        await Future<void>.delayed(const Duration(milliseconds: 40));
      } while (mounted && result['hasMore'] == true);
    } catch (_) {
      if (mounted) {
        _error =
            'No se pudo indexar. Revisa los permisos de fotos, vídeos y audio. Requiere Android 11 o posterior.';
      }
    } finally {
      if (mounted) setState(() => _indexing = false);
    }
  }

  /// Cursor compuesto: la página anterior no depende del número de filas recientes.
  Future<void> _read({bool earlier = false}) async {
    if (!mounted) return;
    if (_reading) {
      _reload = true;
      return;
    }
    _reading = true;
    try {
      final values = _ordered;
      final page = await _client.page(
        before: earlier && values.isNotEmpty ? values.last : null,
      );
      if (!mounted) return;
      setState(() {
        for (final raw in (page['rows'] as List? ?? [])) {
          final row = Map<String, dynamic>.from(raw as Map);
          _rows['${row['uri']}'] = row;
        }
        if (earlier || values.length <= 60) _more = page['hasMore'] == true;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo leer el índice local.');
    } finally {
      _reading = false;
      if (mounted && _reload) {
        _reload = false;
        unawaited(_read());
      }
    }
  }

  List<Map<String, dynamic>> get _ordered =>
      _rows.values.toList()..sort((a, b) {
        final bTime = int.tryParse('${b['modified'] ?? ''}') ?? 0;
        final aTime = int.tryParse('${a['modified'] ?? ''}') ?? 0;
        final time = bTime.compareTo(aTime);
        return time != 0 ? time : '${b['uri']}'.compareTo('${a['uri']}');
      });

  @override
  Widget build(BuildContext context) {
    final isStatuses = _kindFilter == 'status';
    final rows = isStatuses
        ? _statusRows
        : (_kindFilter == null
              ? _ordered
              : _ordered.where((r) => r['kind'] == _kindFilter).toList(growable: false));
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Material(
        // Hereda el tema activo y aísla el texto del fondo modal.
        color: colors.surface,
        child: Column(
          children: [
            _buildMediaLibraryHeader(
              context: context,
              kindFilter: _kindFilter,
              indexing: _indexing,
              reading: _reading,
              hasMore: _more,
              onSelectKind: (k) {
                setState(() => _kindFilter = k);
                if (k == 'status') unawaited(_loadStatuses());
              },
              onSync: _sync,
              onLoadMore: () => _read(earlier: true),
              onRefreshStatuses: () => unawaited(_loadStatuses()),
              onAuthorizeStatuses: _authorizeStatuses,
            ),
            if (_indexing) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
          Expanded(
            child: rows.isEmpty
                ? (isStatuses
                      ? _buildStatusesAccessCard(
                          context: context,
                          hasPermission: _hasStatusPerm,
                          onAuthorize: _authorizeStatuses,
                        )
                      : const Center(child: Text('Sin archivos indexados accesibles.')))
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 190,
                    ),
                    itemCount: rows.length,
                    itemBuilder: (_, i) => WhatsAppMediaLibraryTile(
                      key: ValueKey('${rows[i]['uri']}|${rows[i]['generation']}'),
                      row: rows[i],
                      client: _client,
                    ),
                  ),
          ),
        ],
      ),
      ),
    );
  }
}
