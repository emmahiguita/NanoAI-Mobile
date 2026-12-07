import 'package:flutter/material.dart';

import '../../engine/intelligence/document_intelligence_report.dart';
import '../../engine/intelligence/document_rag_search.dart';
import '../../engine/intelligence/logic_reasoning_engine.dart';
import '../../engine/intelligence/math_expression_evaluator.dart';
import 'document_studio_widgets.dart';

/// Ejecuta búsqueda RAG determinista sobre el texto extraído del documento.
String runDocumentRagQuery(DocumentIntelligenceReport report, String query) {
  final hits = const DocumentRagSearch().queryText(report.rawText, query, topK: 3);
  return hits.isEmpty
      ? 'Sin coincidencias para "$query".'
      : hits.map((h) => '[#${h.chunkIndex} · ${h.score.toStringAsFixed(1)}]\n${h.excerpt}').join('\n\n');
}

/// Evalúa una expresión matemática o fórmula lógica proposicional.
String runDocumentMathOrLogic(String input) {
  final isLogic = RegExp(r'\b(AND|OR|NOT|IMPLIES|XOR|IFF)\b|->|=>|<->|&&|\|\|').hasMatch(input);
  if (isLogic) {
    final lRes = const LogicReasoningEngine().evaluateFormula(input);
    return lRes.truthTableRows.isEmpty ? lRes.summary : '${lRes.summary}\n${lRes.truthTableRows.join('\n')}';
  }
  final mRes = const MathExpressionEvaluator().evaluate(input);
  return mRes.detail.isNotEmpty ? mRes.detail : mRes.formatted;
}

/// QUÉ HACE: Panel reutilizable de herramientas auxiliares de Document Studio
///   (métricas lingüísticas, consulta RAG sobre el documento y calculadora lógica/matemática).
/// CÓMO FUNCIONA: Recibe controladores y callbacks desde `DocumentStudioScreen`
///   y usa `Semantics` en lugar de `Tooltip` para evitar dependencias de Overlay.
/// POR QUÉ EXISTE: Aplica SRP para mantener `document_studio_screen.dart` por
///   debajo de 200 líneas y facilitar el layout adaptable en 2 columnas horizontal.
class DocumentStudioToolsPanel extends StatelessWidget {
  const DocumentStudioToolsPanel({
    super.key,
    required this.report,
    required this.queryCtrl,
    required this.calcCtrl,
    required this.queryOutput,
    required this.calcOutput,
    required this.onRunRag,
    required this.onRunMathOrLogic,
  });

  final DocumentIntelligenceReport? report;
  final TextEditingController queryCtrl;
  final TextEditingController calcCtrl;
  final String? queryOutput;
  final String? calcOutput;
  final VoidCallback onRunRag;
  final VoidCallback onRunMathOrLogic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = report;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DocumentMetricPill(
                label: 'Idioma',
                value: r.linguisticProfile.detectedLanguage.toUpperCase(),
                color: theme.colorScheme.onSurface,
              ),
              DocumentMetricPill(
                label: 'Palabras',
                value: '${r.linguisticProfile.wordCount}',
                color: theme.colorScheme.onSurface,
              ),
              DocumentMetricPill(
                label: 'Reglas',
                value: '${r.logicAnalysis.rulesDetected.length}',
                color: theme.colorScheme.onSurface,
              ),
            ],
          ),
          const SizedBox(height: 12),
        DocumentStudioCard(
          title: 'Preguntar al documento',
          icon: Icons.manage_search_rounded,
          accent: theme.colorScheme.onSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: queryCtrl,
                decoration: InputDecoration(
                  hintText: 'Ej: ¿Cuál es el total o la fecha?',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: Semantics(
                    label: 'Buscar en el documento',
                    button: true,
                    child: IconButton(
                      icon: const Icon(Icons.search_rounded),
                      onPressed: onRunRag,
                    ),
                  ),
                ),
                onSubmitted: (_) => onRunRag(),
              ),
              if (queryOutput != null) ...[
                const SizedBox(height: 10),
                SelectableText(queryOutput!),
              ],
            ],
          ),
        ),
        ],
        if (r != null)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55)),
            ),
            child: ExpansionTile(
              leading: Icon(Icons.calculate_rounded, size: 20, color: theme.colorScheme.primary),
              title: Text('Herramientas avanzadas', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              shape: const Border(),
              collapsedShape: const Border(),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                TextField(
                  controller: calcCtrl,
                  decoration: InputDecoration(
                    hintText: 'Cálculo o lógica (ej: 120 * 1.19)',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: Semantics(
                      label: 'Evaluar expresión',
                      button: true,
                      child: IconButton(
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: onRunMathOrLogic,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => onRunMathOrLogic(),
                ),
                if (calcOutput != null) ...[
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerLeft, child: SelectableText(calcOutput!)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
