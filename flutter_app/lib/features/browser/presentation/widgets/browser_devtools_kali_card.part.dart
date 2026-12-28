// browser_devtools_kali_card.part.dart — Tarjeta Kali PRoot + Export HAR + Linux WASM.
// QUÉ HACE: Renderiza la consola real de herramientas defensivas Kali PRoot sobre el host
//   activo (`curl -I`, `openssl`, `nmap -sT`, `DNS`), exporta HAR 1.2 a `/root/captures`
//   y ofrece acceso directo a entornos Linux reales en WebAssembly (`webvm.io` y `v86`).
// CÓMO FUNCIONA: Extiende [_BrowserDevToolsSecurityViewState] llamando a [BrowserKaliBridge]
//   con streaming línea a línea sin bloquear el hilo UI.
// POR QUÉ EXISTE: Separa la capa Kali/WebVM de los hallazgos HTTP/TLS (< 199 líneas, SRP).

part of 'browser_devtools_security_view.dart';

extension _BrowserDevToolsKaliCard on _BrowserDevToolsSecurityViewState {
  /// Construye el bloque Kali NetHunter PRoot + Exportar HAR + Linux en Web (WASM).
  Widget _buildKaliAndWebLinuxSection(ColorScheme scheme) {
    final st = _kaliStatus;
    final caps = st?.capabilities;
    final hasCli = st?.kaliInstalled == true || st?.rootfsInstalled == true;
    final detectedBins = <String>{
      ...(st?.kaliTools.entries.where((e) => e.value).map((e) => e.key) ?? const <String>[]),
      ...(caps?.availableTools.entries.where((e) => e.value).map((e) => e.key) ?? const <String>[]),
    }.toList();

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant, width: 0.7),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                st?.kaliInstalled == true ? Icons.terminal_rounded : Icons.security_rounded,
                size: 16,
                color: st?.kaliInstalled == true ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  st == null
                      ? 'Termux CLI / Kali · Comprobando entorno real...'
                      : st.kaliInstalled
                          ? 'Kali PRoot activo · ${detectedBins.isEmpty ? "base" : detectedBins.take(6).join(", ")}'
                          : st.rootfsInstalled
                              ? 'Termux/NanoShell CLI activo · ${detectedBins.isEmpty ? "base" : detectedBins.take(6).join(", ")}'
                              : 'CLI Linux no instalado (auditoría Dart/TLS/TCP nativa activa)',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              if (st?.kaliInstalled != true)
                TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => GoRouter.maybeOf(context)?.push('/terminal'),
                  child: const Text('Instalar', style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          if (caps != null) ...[
            const SizedBox(height: 4),
            Text(
              'Interfaces: ${caps.activeInterfaces.isEmpty ? "sin red" : caps.activeInterfaces.take(4).join(", ")}'
              '${caps.vpnActive ? " · VPN: ${caps.vpnInterfaces.join(",")}" : ""}',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 10,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final cmd in const [
                ('headers', 'CLI curl -I'),
                ('tls', 'CLI TLS x509'),
                ('nmap_fast', 'CLI Nmap Top20'),
                ('dns', 'CLI DNS'),
                ('nuclei_headers', 'CLI Nuclei'),
                ('subfinder', 'CLI Subfinder'),
                ('testssl', 'CLI testssl'),
              ])
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  shape: const StadiumBorder(),
                  label: Text(cmd.$2, style: const TextStyle(fontFamily: 'Inter', fontSize: 10.5)),
                  onPressed: _runningKali || !hasCli
                      ? null
                      : () => _runKaliCommand(cmd.$1),
                ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                shape: const StadiumBorder(),
                avatar: const Icon(Icons.save_alt_rounded, size: 14),
                label: const Text('HAR -> Captures', style: TextStyle(fontFamily: 'Inter', fontSize: 10.5)),
                onPressed: widget.resources.isEmpty ? null : _exportHarToCaptures,
              ),
            ],
          ),
          if (_kaliOutput.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  _kaliOutput.join('\n'),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 10,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
          const Divider(height: 16),
          Text(
            'Linux en la Web (WebAssembly cliente · sin sockets TCP raw por sandbox navegador)',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in BrowserKaliBridge.webLinuxPresets)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  shape: const StadiumBorder(),
                  avatar: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: Text(preset.title, style: const TextStyle(fontFamily: 'Inter', fontSize: 10.5)),
                  onPressed: () {
                    widget.onOpenUrlTab?.call(preset.url);
                    BrowserDialogHelper.showFeedback(context, 'Abriendo ${preset.title} en nueva pestaña');
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
