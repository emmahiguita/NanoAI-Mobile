// QUÉ: separa la identidad visual del estado y las acciones de una sesión web.
// CÓMO: Qwen usa su símbolo oficial solo en dominios reconocidos; otros usan inicial.
// POR QUÉ: el nombre editable de un proveedor personalizado no acredita su identidad.
import 'package:flutter/material.dart';
import '../../../../core/widgets/qwen_brand_icon.dart';

class AiWebProviderIcon extends StatelessWidget {
  const AiWebProviderIcon({super.key, required this.name, required this.url});
  final String name;
  final String url;

  static bool isQwenUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri?.scheme == 'https' &&
        (uri?.host == 'qwen.ai' || uri?.host == 'chat.qwen.ai');
  }

  @override
  Widget build(BuildContext context) {
    if (isQwenUrl(url)) return const QwenBrandIcon(size: 38);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: isDark
            ? scheme.primary.withValues(alpha: 0.12)
            : scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? scheme.primary.withValues(alpha: 0.22)
              : scheme.primary.withValues(alpha: 0.16),
          width: 0.8,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 16,
          fontFamily: 'Inter',
        ),
      ),
    );
  }
}
