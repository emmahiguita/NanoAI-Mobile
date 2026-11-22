part of 'skill_manager_screen.dart';

/// Extension con las operaciones de hidratación, importación y borrado de skills.
extension _SkillManagerActions on _SkillManagerScreenState {
  /// Hidrata la biblioteca después de cada operación y bloquea pulsaciones dobles.
  Future<void> _update({
    Future<String> Function()? operation,
    String errorMessage = 'No se pudo abrir la biblioteca de skills.',
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final store = ref.read(promptSkillStoreProvider);
    try {
      await store.load();
      final result = await operation?.call();
      if (!mounted) return;
      setState(() {
        _skills = store.all();
        _loaded = true;
      });
      if (result != null) _message(result);
    } on FormatException {
      if (mounted) _message('Revisa la URL o el formato de SKILL.md.');
    } on Object {
      if (mounted) _message(errorMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Recoge el borrador en su propia pantalla y usa el importador existente.
  Future<void> _import({required bool fromUrl}) async {
    final source = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => SkillImportScreen(fromUrl: fromUrl)),
    );
    if (!mounted || source == null) return;
    final store = ref.read(promptSkillStoreProvider);
    await _update(
      operation: () async {
        const importer = PromptSkillImporter();
        final skill = fromUrl
            ? await importer.fromUrl(source)
            : importer.fromText(source);
        if (!mounted) return 'Importación cancelada.';
        await store.save(skill);
        return 'Skill “${skill.name}” añadida a la biblioteca.';
      },
      errorMessage: 'No se pudo importar la skill. Revisa la conexión.',
    );
  }

  /// Importa un archivo local .md o .txt desde el almacenamiento del dispositivo.
  Future<void> _importLocalFile() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['md', 'txt'],
      withData: true,
    );
    if (!mounted || picked == null || picked.files.isEmpty) return;
    final file = picked.files.single;
    final bytes = file.bytes ??
        (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (!mounted || bytes == null) return;
    final markdown = utf8.decode(bytes, allowMalformed: false);
    final store = ref.read(promptSkillStoreProvider);
    await _update(
      operation: () async {
        const importer = PromptSkillImporter();
        final skill = importer.fromLocalFile(markdown, fileName: file.name);
        await store.save(skill);
        return 'Archivo “${skill.name}” importado.';
      },
      errorMessage: 'No se pudo leer el archivo Markdown.',
    );
  }

  /// Instala las plantillas integradas de Nano sin sobrescribir las existentes.
  Future<void> _installPresets() async {
    final store = ref.read(promptSkillStoreProvider);
    await _update(
      operation: () async {
        final existing = store.all().map((s) => s.name).toSet();
        var added = 0;
        for (final preset in PromptSkillPresets.defaults()) {
          if (!existing.contains(preset.name)) {
            await store.save(preset);
            added++;
          }
        }
        return added == 0
            ? 'Todas las plantillas ya estaban instaladas.'
            : '$added plantilla(s) instaladas.';
      },
      errorMessage: 'No se pudieron instalar las plantillas.',
    );
  }

  Future<void> _toggleSkill(PromptSkill skill, bool enabled) async {
    final store = ref.read(promptSkillStoreProvider);
    await _update(
      operation: () async {
        await store.toggle(skill.name, enabled);
        return enabled ? 'Skill activada.' : 'Skill pausada.';
      },
      errorMessage: 'No se pudo cambiar el estado de la skill.',
    );
  }

  Future<void> _inspectSkill(PromptSkill skill) async {
    final updated = await showSkillDetailSheet(context: context, skill: skill);
    if (!mounted || updated == null) return;
    final store = ref.read(promptSkillStoreProvider);
    await _update(
      operation: () async {
        await store.save(updated);
        return 'Skill “${updated.name}” actualizada.';
      },
      errorMessage: 'No se pudo guardar la skill.',
    );
  }

  /// Pide confirmación antes de quitar una instrucción instalada.
  Future<void> _remove(PromptSkill skill) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitar skill'),
        content: Text('¿Quitar “${skill.name}” de esta biblioteca?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    final store = ref.read(promptSkillStoreProvider);
    await _update(
      operation: () async {
        await store.remove(skill.name);
        return 'Skill eliminada.';
      },
      errorMessage: 'No se pudo quitar la skill.',
    );
  }

  /// Presenta resultados en la pantalla propietaria de la biblioteca.
  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Fila de skill con interruptor activo/pausado, visor y eliminación protegida.
  Widget _buildSkillRow(PromptSkill skill, AutomationVisualPalette visual) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      visualDensity: VisualDensity.compact,
      onTap: _busy ? null : () => _inspectSkill(skill),
      leading: Icon(
        Icons.description_outlined,
        color: skill.enabled ? visual.accent : visual.textMuted,
        size: 20,
      ),
      title: Text(
        skill.name,
        style: TextStyle(
          color: skill.enabled ? visual.text : visual.textMuted,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        skill.description,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: visual.textMuted, fontSize: 11),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch.adaptive(
            value: skill.enabled,
            onChanged: _busy ? null : (v) => _toggleSkill(skill, v),
          ),
          IconButton(
            tooltip: 'Quitar ${skill.name}',
            icon: Icon(Icons.delete_outline_rounded, color: visual.textMuted, size: 18),
            onPressed: _busy ? null : () => _remove(skill),
          ),
        ],
      ),
    );
  }
}
