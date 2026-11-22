/// NANO-PERSONAL-MEMORY-TAB — Pestaña "Memoria" de Nano Personal.
///
/// QUÉ HACE:
/// Muestra y gestiona los datos que Nano conoce sobre el usuario
/// (preferencias, actividades, rutinas, lugares) para responder con la verdad.
///
/// CÓMO FUNCIONA:
/// Lee y escribe directamente en [PersonaRepository] durable en SQLite
/// (tabla de memorias personales), permitiendo añadir, editar y eliminar hechos.
///
/// POR QUÉ:
/// Separa claramente "cómo hablo" de "qué sabe Nano sobre mí",
/// otorgando control y transparencia total al usuario sobre sus datos.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'nano_personal_tab_padding.dart';
import 'nano_personal_liquid_controls.dart';
import '../../personal_agent/application/persona_repository.dart';
import '../../personal_agent/domain/personal_memory.dart';
import '../automation_visual_theme.dart';
import '../widgets/nano_corner_menu.dart';
import 'nano_personal_memory_dialog.dart';

part 'nano_personal_memory_tab_view.part.dart';

class NanoPersonalMemoryTab extends StatefulWidget {
  const NanoPersonalMemoryTab({super.key});

  @override
  State<NanoPersonalMemoryTab> createState() => _NanoPersonalMemoryTabState();
}

class _NanoPersonalMemoryTabState extends State<NanoPersonalMemoryTab> {
  List<PersonalMemory> _memories = [];
  bool _loading = true;
  bool _writing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMemories();
  }

  Future<void> _loadMemories() async {
    try {
      final list = await PersonaRepository.instance.listPersonalMemories(
        scopeKey: 'owner',
      );
      if (!mounted) return;
      setState(() {
        _memories = list;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudieron leer las memorias.';
        });
      }
    }
  }

  Future<void> _addOrEditMemory([PersonalMemory? existing]) async {
    if (_writing) return;
    final memory = await NanoPersonalMemoryDialog.show(context, existing);
    if (memory != null && mounted) {
      setState(() => _writing = true);
      try {
        await PersonaRepository.instance.savePersonalMemory(memory);
        await _loadMemories();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo guardar el dato.')),
          );
        }
      } finally {
        if (mounted) setState(() => _writing = false);
      }
    }
  }

  Future<void> _deleteMemory(PersonalMemory memory) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      await PersonaRepository.instance.deletePersonalMemory(memory.id);
      await _loadMemories();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo eliminar el dato.')),
        );
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  /// Delega la presentacion manteniendo los controladores y sus callbacks originales.
  @override
  Widget build(BuildContext context) => _buildView(context);
}
