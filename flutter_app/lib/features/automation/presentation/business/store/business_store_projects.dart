import 'package:flutter/material.dart';

/// Fichas editoriales visibles en la Tienda, separadas del inventario de ventas.
class BusinessStoreProjects extends StatelessWidget {
  const BusinessStoreProjects({super.key, required this.query});
  final String query;

  /// Usa la misma consulta de la Tienda para encontrar proyectos por nombre o funcion.
  static List<_Project> _matches(String query) {
    final words = query.toLowerCase().trim().split(RegExp(r'\s+'));
    return _projects.where((project) {
      final text = [
        project.name,
        project.summary,
        project.description,
        ...project.functions,
      ].join(' ').toLowerCase();
      return words.every(text.contains);
    }).toList();
  }

  /// Permite mostrar un unico estado vacio para ambos tipos de resultados.
  static bool hasMatches(String query) => _matches(query).isNotEmpty;

  /// Presenta una fila por proyecto y abre su ficha completa al tocarla.
  @override
  Widget build(BuildContext context) {
    final matches = _matches(query);
    if (matches.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Proyectos', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, project) in matches.indexed) ...[
                  if (index > 0) const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: Icon(project.icon),
                    title: Text(project.name),
                    subtitle: Text(project.summary),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => _ProjectDetail(project: project),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Conserva el contenido editorial de cada ficha junto a su icono.
typedef _Project = ({
  String name,
  String summary,
  String description,
  List<String> functions,
  String characteristic,
  String value,
  IconData icon,
});

const _projects = <_Project>[
  (
    name: 'Nano',
    summary: 'IA local y automatización',
    description:
        'Asistente para Android que combina chat con modelos locales y herramientas de automatización.',
    functions: [
      'Chat con modelos locales',
      'Automatización móvil',
      'Herramientas y conectores',
    ],
    characteristic:
        'Ejecuta modelos compatibles directamente en el dispositivo.',
    value: 'Más control sobre dónde se procesan tus datos.',
    icon: Icons.auto_awesome_outlined,
  ),
  (
    name: 'Buen Tiempo',
    summary: 'Asistencia por código QR',
    description:
        'Aplicación para registrar asistencia mediante el escaneo de un código QR.',
    functions: ['Escaneo de código QR', 'Registro de asistencia'],
    characteristic: 'El código QR sirve como punto de entrada al registro.',
    value: 'Reduce la captura manual de asistencia.',
    icon: Icons.qr_code_scanner,
  ),
];

/// Ficha desplazable que mantiene legibles las secciones con texto ampliado.
class _ProjectDetail extends StatelessWidget {
  const _ProjectDetail({required this.project});
  final _Project project;

  /// Muestra datos del proyecto y el estado comercial sin crear un precio.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(project.name)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 96),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Icon(
                    project.icon,
                    size: 36,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(project.summary, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(project.description, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 24),
                Text('Funciones', style: theme.textTheme.titleMedium),
                for (final function in project.functions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check, size: 18),
                    title: Text(function),
                  ),
                const Divider(),
                const SizedBox(height: 12),
                Text('Características', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(project.characteristic),
                const SizedBox(height: 20),
                Text('Valor', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(project.value),
                const SizedBox(height: 24),
                Text('Precio por confirmar', style: theme.textTheme.labelLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
