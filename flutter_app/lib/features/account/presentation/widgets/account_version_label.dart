import 'package:flutter/material.dart';
import '../../../../core/config/app_build_info.dart';

/// Versión inyectada por el sistema de build existente; no presenta 0.0.0 como real.
class AccountVersionLabel extends StatelessWidget {
  const AccountVersionLabel({super.key});

  /// Sin dato de build muestra un límite explícito, sin consultar datos privados.
  @override
  Widget build(BuildContext context) {
    const version = AppBuildInfo.appVersion;
    final available = version.isNotEmpty && version != '0.0.0' && version != 'unknown';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(available ? 'Nano AI · $version' : 'Nano AI · Versión no disponible',
        textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}