import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';

/// Editor de importación. El controlador se libera con su ruta y el
/// administrador recibe el contenido solo tras la acción del usuario.
class SkillImportScreen extends StatefulWidget {
  const SkillImportScreen({super.key, required this.fromUrl});

  final bool fromUrl;

  @override
  State<SkillImportScreen> createState() => _SkillImportScreenState();
}

class _SkillImportScreenState extends State<SkillImportScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  /// Deja espacio al teclado y permite pegar el documento completo.
  @override
  Widget build(BuildContext context) {
    final fromUrl = widget.fromUrl;
    return Scaffold(
      appBar: AppBar(
        title: NanoDrawerHeader(
          child: Text(fromUrl ? 'Importar desde URL' : 'Pegar SKILL.md'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              fromUrl
                  ? 'Usa la URL HTTPS directa al archivo SKILL.md.'
                  : 'Pega el archivo completo, incluidos el nombre y la descripción.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _input,
              keyboardType: fromUrl
                  ? TextInputType.url
                  : TextInputType.multiline,
              minLines: fromUrl ? 1 : 5,
              maxLines: fromUrl ? 1 : 12,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: fromUrl
                    ? 'URL de SKILL.md'
                    : 'Contenido de SKILL.md',
                alignLabelWithHint: !fromUrl,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _input,
                builder: (context, value, _) => FilledButton(
                  onPressed: value.text.trim().isEmpty
                      ? null
                      : () => Navigator.pop(context, value.text),
                  child: const Text('Importar'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
