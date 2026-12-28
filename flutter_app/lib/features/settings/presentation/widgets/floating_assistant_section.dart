import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../automation/presentation/automation_visual_theme.dart';
import '../../../chat/nano_everywhere/nano_floating_system.dart';

/// Control del Asistente Flotante fuera de Nano AI estilo iOS.
class FloatingAssistantSection extends StatefulWidget {
  const FloatingAssistantSection({super.key});

  @override
  State<FloatingAssistantSection> createState() =>
      _FloatingAssistantSectionState();
}

class _FloatingAssistantSectionState extends State<FloatingAssistantSection>
    with WidgetsBindingObserver {
  final _system = const NanoFloatingSystem();
  bool _isActive = false;
  bool _hasPermission = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkStatus();
    }
  }

  Future<void> _checkStatus() async {
    try {
      final permitted = await _system.permitted;
      final active = permitted && await _system.active;
      if (mounted) {
        setState(() {
          _hasPermission = permitted;
          _isActive = active;
        });
      }
    } catch (_) {
      if (mounted) _showError();
    }
  }

  Future<void> _toggleAssistant(bool enable) async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.selectionClick();

    try {
      if (enable) {
        if (!_hasPermission) {
          await _system.requestPermission();
          return;
        }
        final ok = await _system.show();
        if (mounted) setState(() => _isActive = ok);
      } else {
        await _system.hide();
        if (mounted) setState(() => _isActive = false);
      }
    } catch (_) {
      if (mounted) _showError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'No se pudo actualizar el asistente flotante.',
        style: TextStyle(fontFamily: 'Inter', decoration: TextDecoration.none),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AutomationSectionLabel('Burbuja flotante en pantalla'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                CupertinoIcons.circle_grid_hex,
                color: _isActive ? colors.primary : colors.onSurfaceVariant,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Búho flotante sobre otras apps',
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isActive
                          ? 'Activo: burbuja del búho visible sobre cualquier app.'
                          : 'Activa la burbuja flotante para usar Nano desde cualquier app.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                value: _isActive,
                onChanged: _busy ? null : _toggleAssistant,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
