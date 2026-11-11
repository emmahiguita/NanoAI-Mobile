import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart' show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

import '../../engine/skills/prompt_skill.dart';
import '../../engine/skills/prompt_skill_importer.dart';
import '../../engine/skills/prompt_skill_provider.dart';
import '../skill_dev_section.dart';
import 'skill_import_screen.dart';

/// Administra por separado instrucciones de chat y automatizaciones verificadas.
class SkillManagerScreen extends ConsumerStatefulWidget {
  const SkillManagerScreen({super.key});

  @override
  ConsumerState<SkillManagerScreen> createState() => _SkillManagerScreenState();
}

class _SkillManagerScreenState extends ConsumerState<SkillManagerScreen> {
  List<PromptSkill> _skills = const [];
  bool _busy = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _update();
  }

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
  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Agrupa importación, biblioteca y automatizaciones en una lista adaptable.
  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = isLandscape
        ? kNanoBarScrollReserveLandscape
        : kNanoBarScrollReserve;

    final chatSection = <Widget>[
      const Text('Importa SKILL.md para añadir instrucciones al chat.'),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _import(fromUrl: true),
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text('Desde URL'),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : () => _import(fromUrl: false),
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: const Text('Pegar SKILL.md'),
          ),
        ],
      ),
      if (_busy) const LinearProgressIndicator(),
      const SizedBox(height: 14),
      Text('Instrucciones de chat', style: title),
      if (_loaded && _skills.isEmpty)
        const ListTile(title: Text('Aún no hay skills importadas.')),
      if (!_loaded && !_busy)
        TextButton(onPressed: _update, child: const Text('Volver a cargar')),
      for (final skill in _skills)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.description_outlined),
          title: Text(skill.name),
          subtitle: Text(skill.description, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            tooltip: 'Quitar ${skill.name}',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _busy ? null : () => _remove(skill),
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const NanoDrawerHeader(child: Text('Skills de Nano')),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, bottomReserve),
          children: [
            if (isLandscape)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: chatSection)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Automatizaciones verificadas', style: title),
                        const SizedBox(height: 8),
                        const SkillDevSection(),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              ...chatSection,
              const Divider(height: 32),
              Text('Automatizaciones verificadas', style: title),
              const SizedBox(height: 8),
              const SkillDevSection(),
            ],
          ],
        ),
      ),
    );
  }
}
