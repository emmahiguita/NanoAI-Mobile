import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

import '../../engine/skills/prompt_skill.dart';
import '../../engine/skills/prompt_skill_importer.dart';
import '../../engine/skills/prompt_skill_presets.dart';
import '../../engine/skills/prompt_skill_provider.dart';
import '../automation_visual_theme.dart';
import '../skill_dev_section.dart';
import 'bot_skills_catalog_section.dart';
import 'skill_detail_sheet.dart';
import 'skill_import_screen.dart';

part 'skill_manager_actions.part.dart';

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

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AutomationVisual.theme(context),
      child: Builder(
        builder: (context) {
          final visual = AutomationVisual.of(context);
          final isDark = visual.isDark;
          final isLandscape =
              MediaQuery.orientationOf(context) == Orientation.landscape;
          final bottomReserve = isLandscape
              ? kNanoBarScrollReserveLandscape
              : kNanoBarScrollReserve;
          final titleStyle = TextStyle(
            fontFamily: 'Inter',
            color: visual.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          );
          final outStyle = OutlinedButton.styleFrom(
            foregroundColor: visual.text,
            side: BorderSide(
              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.16),
              width: 0.8,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          );

          final chatSection = <Widget>[
            Text(
              'Importa SKILL.md, archivos .md o plantillas para añadir instrucciones al chat.',
              style: TextStyle(fontFamily: 'Inter', color: visual.textMuted, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _import(fromUrl: true),
                  style: outStyle,
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: const Text('Desde URL'),
                ),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _import(fromUrl: false),
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Pegar SKILL.md'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _importLocalFile,
                  style: outStyle,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Archivo .md'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _installPresets,
                  style: outStyle,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Plantillas'),
                ),
              ],
            ),
            if (_busy) ...[const SizedBox(height: 8), const LinearProgressIndicator()],
            const SizedBox(height: 16),
            Text('Instrucciones de chat', style: titleStyle),
            if (_loaded && _skills.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Aún no hay skills importadas.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: visual.textMuted,
                    fontSize: 13.5,
                  ),
                ),
              ),
            if (!_loaded && !_busy)
              TextButton(
                onPressed: _update,
                child: Text('Volver a cargar', style: TextStyle(color: visual.accent)),
              ),
            for (final skill in _skills) _buildSkillRow(skill, visual),
          ];

          return Scaffold(
            backgroundColor: Colors.transparent,
            body: Stack(
              fit: StackFit.expand,
              children: [
                const AutomationBackdrop(),
                SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back_rounded, size: 22),
                              color: visual.text,
                              tooltip: 'Regresar',
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Skills de Nano',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: visual.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(16, 8, 16, bottomReserve),
                          children: [
                            ...chatSection,
                            Divider(height: 32, color: visual.line),
                            Text('Automatizaciones verificadas', style: titleStyle),
                            const SizedBox(height: 8),
                            const SkillDevSection(),
                            Divider(height: 32, color: visual.line),
                            BotSkillsCatalogSection(visual: visual),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
