// whatsapp_media_statuses_banner.part.dart — Cabecera, filtros y autorización SAF para Estados (.Statuses).
//
// QUÉ HACE:
// Renderiza la cabecera con filtros de tipo (Todo, Fotos, Vídeos, Audio, Estados),
// barra de acciones (sincronizar índice / autorizar carpetas SAF) y la tarjeta de
// autorización oficial `ACTION_OPEN_DOCUMENT_TREE` para `.Statuses`.
//
// CÓMO FUNCIONA:
// Parte de `WhatsAppMediaLibrary`; recibe callbacks del estado padre sin duplicar lógica.
//
// POR QUÉ EXISTE:
// Mantiene `whatsapp_media_library.dart` estrictamente por debajo de 200 líneas (SRP).
part of 'whatsapp_media_library.dart';

Widget _buildMediaLibraryHeader({
  required BuildContext context,
  required String? kindFilter,
  required bool indexing,
  required bool reading,
  required bool hasMore,
  required ValueChanged<String?> onSelectKind,
  required VoidCallback onSync,
  required VoidCallback onLoadMore,
  required VoidCallback onRefreshStatuses,
  required ValueChanged<bool> onAuthorizeStatuses,
}) {
  final isStatuses = kindFilter == 'status';
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListTile(
        title: const Text('Multimedia de WhatsApp'),
        subtitle: const Text(
          'Archivos autorizados · sin asignación automática a chats',
        ),
        trailing: IconButton(
          tooltip: 'Cerrar biblioteca',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Solo archivos publicados en MediaStore del almacenamiento principal y carpetas .Statuses autorizadas vía SAF.',
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            for (final (k, lbl) in const [
              (null, 'Todo'),
              ('image', 'Fotos'),
              ('video', 'Vídeos'),
              ('audio', 'Audio'),
              ('status', 'Estados'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(lbl),
                  selected: kindFilter == k,
                  onSelected: (_) => onSelectKind(k),
                ),
              ),
          ],
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            if (isStatuses) ...[
              TextButton.icon(
                onPressed: onRefreshStatuses,
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar estados'),
              ),
              TextButton.icon(
                onPressed: () => onAuthorizeStatuses(false),
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('WA Normal'),
              ),
              TextButton.icon(
                onPressed: () => onAuthorizeStatuses(true),
                icon: const Icon(Icons.store_rounded),
                label: const Text('WA Business'),
              ),
            ] else ...[
              TextButton.icon(
                onPressed: indexing ? null : onSync,
                icon: const Icon(Icons.sync),
                label: const Text('Actualizar índice'),
              ),
              if (hasMore)
                TextButton(
                  onPressed: reading ? null : onLoadMore,
                  child: const Text('Más archivos'),
                ),
            ],
          ],
        ),
      ),
    ],
  );
}

Widget _buildStatusesAccessCard({
  required BuildContext context,
  required bool hasPermission,
  required ValueChanged<bool> onAuthorize,
}) {
  final cs = Theme.of(context).colorScheme;
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_motion_rounded, size: 38, color: cs.primary),
          const SizedBox(height: 10),
          Text(
            hasPermission
                ? 'Sin estados temporales visibles todavía'
                : 'Autoriza la carpeta .Statuses para ver estados temporales',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            'Android requiere autorización directa de la carpeta oficial de WhatsApp (SAF). '
            'Solo muestra estados vistos recientemente y permite guardarlos en Nano.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => onAuthorize(false),
                icon: const Icon(Icons.folder_open_rounded, size: 17),
                label: const Text('Estados WhatsApp'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => onAuthorize(true),
                icon: const Icon(Icons.store_rounded, size: 17),
                label: const Text('Estados WA Business'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
