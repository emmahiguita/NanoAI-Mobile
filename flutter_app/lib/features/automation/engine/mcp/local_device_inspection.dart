part of 'local_device_mcp_client.dart';

/// Ejecuta únicamente operaciones de inspection ya autorizadas por el agente.
extension _LocalDeviceInspection on LocalDeviceMcpClient {
  Future<McpToolCallResult?> _inspectionCall(
    McpToolCall call,
    String tool,
  ) async {
    if (tool == 'diagnostics' || tool == 'device.diagnostics') {
      final metrics = await DeviceMetrics.fetch();
      final ramUsed = (metrics.ramTotalMb - metrics.ramAvailableMb).round();
      final ramTotal = metrics.ramTotalMb.round();
      final ramPct = ramTotal > 0
          ? ((ramUsed / ramTotal) * 100).toStringAsFixed(1)
          : 'no disponible';
      final structured = <String, Object?>{
        'batteryPct': metrics.batteryPct,
        'isCharging': metrics.isCharging,
        'ramUsedMb': ramUsed,
        'ramTotalMb': ramTotal,
        'cpuCores': metrics.cpuCores,
        'cpuTempC': metrics.cpuTempC,
      };
      final tempStr = metrics.cpuTempC != null
          ? '${metrics.cpuTempC!.toStringAsFixed(1)}°C'
          : 'No disponible';
      final textReport =
          '### 📱 [Local Device Inspector (MCP)] — Diagnóstico\n\n'
          '> **Diagnóstico de Hardware y Memoria del Dispositivo**\n\n'
          '• 🔋 **Batería:** `${metrics.batteryPct.round()}%` ${metrics.isCharging ? "⚡ *(Cargando)*" : ""}\n'
          '• 💾 **Memoria RAM:** `$ramUsed MB` / `$ramTotal MB` (`$ramPct%` en uso)\n'
          '• ⚡ **CPU Cores:** `${metrics.cpuCores}` | 🌡️ **Temperatura:** `$tempStr` \n'
          '• **Evaluación global:** no realizada; solo se muestran métricas medidas.';

      return McpToolCallResult(
        status: McpOperationStatus.success,
        content: [McpContentItem(type: 'text', text: textReport)],
        structuredContent: structured,
      );
    }

    if (tool == 'app_summary' || tool == 'device.app_summary') {
      int totalApps = 0;
      final sampleNames = <String>[];
      if (_appCatalog != null) {
        final apps = await _appCatalog.refresh();
        totalApps = apps.length;
        final filter = (call.arguments['filter'] as String?)?.toLowerCase();
        for (final app in apps) {
          if (filter == null ||
              app.label.toLowerCase().contains(filter) ||
              app.packageName.toLowerCase().contains(filter)) {
            if (sampleNames.length < 8) {
              sampleNames.add('`${app.label}` (`${app.packageName}`)');
            }
          }
        }
      }

      final structured = <String, Object?>{
        'totalLaunchableApps': totalApps,
        'sampleApps': sampleNames,
      };
      final sampleListStr = sampleNames.isEmpty
          ? '  - *(Sin muestra disponible)*'
          : sampleNames.map((s) => '  - $s').join('\n');
      final textReport =
          '### 📱 [Local Device Inspector (MCP)] — Catálogo de Aplicaciones\n\n'
          '> **Resumen del Sistema de Aplicaciones Instaladas**\n\n'
          '• 📦 **Total Launchable:** `$totalApps` aplicaciones detectadas\n'
          '• 🔍 **Muestra Detectada:**\n'
          '$sampleListStr';

      return McpToolCallResult(
        status: McpOperationStatus.success,
        content: [McpContentItem(type: 'text', text: textReport)],
        structuredContent: structured,
      );
    }

    if (tool == 'system_features' || tool == 'device.system_features') {
      final a11yStatus = await NanoRuntimeApi.instance.agentStatus();
      final a11yBound =
          a11yStatus?['connected'] == true || a11yStatus?['enabled'] == true;
      final structured = <String, Object?>{
        'accessibilityServiceActive': a11yBound,
        'platform': 'Android',
        'mcpSupport': 'McpClientPort 2024-11-05',
      };
      final textReport =
          '### 📱 [Local Device Inspector (MCP)] — Capacidades del Sistema\n\n'
          '> **Estado de Subsistemas y Protocolos Hardware**\n\n'
          '• ♿ **Servicio de Accesibilidad:** `${a11yBound ? "✅ ACTIVO (Bound)" : "⚠️ INACTIVO"}`\n'
          '• 🔌 **Protocolo MCP:** `✅ Habilitado (In-process Binder)`\n'
          '• 🤖 **Plataforma:** `Android OS`';

      return McpToolCallResult(
        status: McpOperationStatus.success,
        content: [McpContentItem(type: 'text', text: textReport)],
        structuredContent: structured,
      );
    }

    // Reutiliza BrowserDomToolHandler sin duplicar lógica ni Firewall.
    if (tool == 'browser_inspect_dom' || tool == 'browser.inspect_dom') {
      final handler = _browserDomHandler;
      if (handler == null) return null;
      final out = await handler.inspectDom();
      return McpToolCallResult(
        status: McpOperationStatus.success,
        content: [McpContentItem(type: 'text', text: out)],
      );
    }
    if (tool == 'browser_list_tabs' || tool == 'browser.list_tabs') {
      final handler = _browserDomHandler;
      if (handler == null) return null;
      final out = await handler.listTabs();
      return McpToolCallResult(
        status: McpOperationStatus.success,
        content: [McpContentItem(type: 'text', text: out)],
      );
    }
    if (tool == 'browser_inspect_services' ||
        tool == 'browser.inspect_services') {
      final ctrl = await _browserDomHandler?.activeController();
      if (ctrl == null) {
        return const McpToolCallResult(
          status: McpOperationStatus.success,
          content: [
            McpContentItem(
              type: 'text',
              text: '[browser.inspect_services] No hay pestaña activa.',
            ),
          ],
        );
      }
      final snap = await BrowserServiceInspector.capture(ctrl);
      final apis = (snap?.resources ?? const [])
          .where((r) => r.isApi)
          .take(25)
          .map((r) => '${r.method.isEmpty ? r.initiator : r.method} '
              '${r.status > 0 ? '[${r.status}] ' : ''}${r.host}${r.path} (${r.durationMs}ms)')
          .toList();
      final report = 'Host: ${snap?.pageHost ?? ''}\n'
          'APIs/Microservicios (${apis.length}):\n${apis.join('\n')}\n'
          'Consola JS (${snap?.consoleLogs.length ?? 0}):\n${(snap?.consoleLogs ?? const []).join('\n')}\n'
          'Workers (${snap?.serviceWorkers.length ?? 0}):\n${(snap?.serviceWorkers ?? const []).join('\n')}';
      return McpToolCallResult(
        status: McpOperationStatus.success,
        content: [McpContentItem(type: 'text', text: report)],
      );
    }

    return null;
  }
}
