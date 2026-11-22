part of 'nano_flasher_tools_screen.dart';

// nano_flasher_tools_widgets.part.dart — Componentes visuales ejecutivos del Flasheador.
//
// QUÉ HACE:
// Renderiza las tarjetas de estado de Bootloader/Particiones, verificador e instalador
// Sideload APK/Imagen y consola interactiva de comandos ADB/Shizuku/Shell.
//
// CÓMO FUNCIONA:
// Extiende [_NanoFlasherToolsScreenState] utilizando [AutomationSurfaceCard] sin bordes
// de color y tipografía monocromática limpia de alto contraste (< 200 líneas).
//
// POR QUÉ:
// Mantiene el módulo modularizado bajo SRP con diseño ejecutivo monocromático.

extension _NanoFlasherToolsView on _NanoFlasherToolsScreenState {
  Widget _buildScaffold(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final slot = '${_partitionData['slot'] ?? ''}'.trim();
    final verifiedBoot = '${_partitionData['verified_boot'] ?? 'N/A'}';
    final flashLocked = '${_partitionData['flash_locked'] ?? 'N/A'}';
    final bootloader = '${_partitionData['bootloader'] ?? 'N/A'}';
    final kernel = '${_partitionData['kernel'] ?? 'N/A'}';

    return Scaffold(
      backgroundColor: visual.canvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Flasheador y Sistema'),
        actions: [
          IconButton(
            onPressed: _busy ? null : _refreshSystemStatus,
            icon: const Icon(CupertinoIcons.refresh, size: 19),
            tooltip: 'Actualizar estado de particiones',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, kNanoBarScrollReserve),
        children: [
          AutomationSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle('ESTADO DE BOOTLOADER Y PARTICIONES', visual),
                const SizedBox(height: 6),
                Text(
                  _deviceSummary,
                  style: TextStyle(color: visual.textMuted, fontSize: 12.5, height: 1.35),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _metricChip('Slot', slot.isEmpty ? 'A' : slot, visual),
                    _metricChip('Verified Boot', verifiedBoot, visual),
                    _metricChip('Lock', flashLocked == '1' ? 'Bloqueado' : flashLocked, visual),
                    _metricChip('Bootloader', bootloader, visual),
                    _metricChip('Kernel', kernel, visual),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _pairShizuku,
                    icon: const Icon(CupertinoIcons.shield_lefthalf_fill, size: 16),
                    label: const Text('Conectar / Autorizar Puente Shizuku-ADB'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AutomationSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle('VERIFICADOR DE IMAGEN (.IMG / .ZIP) Y SIDELOAD APK', visual),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _pickAndInspectImageOrApk,
                        icon: const Icon(CupertinoIcons.doc_checkmark, size: 17),
                        label: const Text('Seleccionar .APK / .IMG / .ZIP'),
                      ),
                    ),
                    if (_selectedApkPath != null) ...[
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _sideloadSelectedApk,
                        icon: const Icon(CupertinoIcons.arrow_down_doc, size: 17),
                        label: const Text('Flashear APK'),
                      ),
                    ],
                  ],
                ),
                if (_selectedFileInfo != null) ...[
                  const SizedBox(height: 8),
                  SelectableText(
                    _selectedFileInfo!,
                    style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: visual.textMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildConsoleCard(visual),
        ],
      ),
    );
  }

  Widget _buildConsoleCard(AutomationVisualPalette visual) {
    const presets = [
      ('Particiones', 'df -h'),
      ('Propiedades Boot', 'getprop | grep -E "boot|slot|ota|crypto"'),
      ('Batería', 'dumpsys battery'),
      ('Kernel', 'uname -a'),
    ];
    return AutomationSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('CONSOLA DE DIAGNÓSTICO ADB / SHIZUKU / SHELL', visual),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in presets)
                ActionChip(
                  label: Text(p.$1, style: const TextStyle(fontSize: 11.5)),
                  onPressed: _busy ? null : () => _runShellCommand(p.$2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cmdCtrl,
            decoration: InputDecoration(
              hintText: 'Comando shell (ej. getprop ro.build.fingerprint)',
              suffixIcon: IconButton(
                icon: const Icon(CupertinoIcons.play_arrow_solid, size: 18),
                onPressed: _busy ? null : () => _runShellCommand(),
              ),
            ),
            onSubmitted: (_) => _runShellCommand(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _pkgCtrl,
            decoration: InputDecoration(
              hintText: 'Inspeccionar paquete vía Shizuku (ej. com.android.shell)',
              suffixIcon: IconButton(
                icon: const Icon(CupertinoIcons.search, size: 18),
                onPressed: _busy ? null : _inspectPackage,
              ),
            ),
            onSubmitted: (_) => _inspectPackage(),
          ),
          if (_consoleOutput.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (visual.isDark ? Colors.black : Colors.white).withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                _consoleOutput,
                style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: visual.text, height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(String text, AutomationVisualPalette visual) => Text(
    text,
    style: TextStyle(color: visual.text, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7),
  );

  Widget _metricChip(String label, String value, AutomationVisualPalette visual) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: (visual.isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      '$label: $value',
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: visual.text),
    ),
  );
}
