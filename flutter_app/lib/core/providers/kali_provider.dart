import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../linux/distributions/alpine_distribution.dart';
import '../services/kali_manager.dart';
import '../services/terminal_dependencies.dart';

/// Dueño compartido del manager Kali real dentro del runtime de terminal.
/// Se expone como provider para que la UI pueda mostrar cobertura instalada
/// sin duplicar estado ni inventar datos.
final kaliProvider = Provider<KaliManager?>((ref) {
  return TerminalDependencies.instance.kali;
});

/// Expone la distribución ligera Alpine ARM64 (~3.8 MB) para Nano Linux UI.
final alpineDistributionProvider = Provider<AlpineDistribution?>((ref) {
  return TerminalDependencies.instance.alpine;
});
