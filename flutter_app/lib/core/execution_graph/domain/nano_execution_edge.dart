/// Conexión dirigida entre dos nodos en un grafo de ejecución de Nano.
///
/// Define la causalidad o el flujo de datos desde el origen ([from])
/// hasta el destino ([to]), con una etiqueta semántica opcional ([label]).
class NanoExecutionEdge {
  const NanoExecutionEdge({
    required this.from,
    required this.to,
    this.label,
  });

  /// Identificador del nodo origen.
  final String from;

  /// Identificador del nodo destino.
  final String to;

  /// Descripción corta opcional de la transición o el mensaje transmitido.
  final String? label;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NanoExecutionEdge &&
          runtimeType == other.runtimeType &&
          from == other.from &&
          to == other.to &&
          label == other.label;

  @override
  int get hashCode => Object.hash(from, to, label);
}
