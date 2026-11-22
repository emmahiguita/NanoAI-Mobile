// cactus_needle_definitions.dart — Metadatos canónicos de Cactus Compute Needle.
// QUÉ HACE: Registra procedencia, arquitectura y benchmarks del micro-modelo Needle 3.
// CÓMO FUNCIONA: Colección inmutable tipada de ModelSourceDefinition para inferencia de herramientas.
// POR QUÉ: Especializado en Tool Calling con Grammar-Constrained Decoding on-device (< 60 líneas, SOLID).
library;

import '../../domain/model_metadata_entities.dart';
import 'model_source_definition.dart';

const Map<String, ModelSourceDefinition> cactusNeedleDefinitions = {
  'Needle-3 (Cactus Compute Tool Sandbox)': ModelSourceDefinition(
    id: 'Needle-3 (Cactus Compute Tool Sandbox)',
    officialRepo: 'cactuscompute/needle-3',
    quantizedRepo: 'cactuscompute/needle-3-cactus-quants',
    developerName: 'Cactus Compute',
    baseArchitecture: 'Simple Attention Network (SAN) + Monarch Hadamard MLPs',
    officialLicense: 'Apache-2.0',
    officialContext: 8192,
    officialVocab: 32000,
    officialParams: 0.1,
    quantizationSource: 'Cactus Compute 2-bit Monarch (8–29 MB)',
    officialBenchmarks: [
      VerifiedBenchmark(
        name: 'JSON Schema Tool-Call Accuracy',
        value: 94.2,
        unit: '% valid grammar',
        source: ModelSource(
          label: 'Cactus Compute Needle Evaluation',
          url: 'https://cactuscompute.com/needle',
          provenance: ModelDataProvenance.official,
        ),
      ),
    ],
    officialCapabilities: [
      VerifiedCapability(
        name: 'Grammar-Constrained Decoding',
        description: 'Mapeo estricto de prompts a schemas de funciones JSON válidas on-device.',
        source: ModelSource(
          label: 'Needle Sandbox',
          url: 'https://cactuscompute.com/needle#sandbox',
          provenance: ModelDataProvenance.official,
        ),
      ),
      VerifiedCapability(
        name: 'Inferencia Ultraligera de 29 MB',
        description: 'Huella de memoria mínima apta para ejecución en CPU móvil sin saturar RAM.',
        source: ModelSource(
          label: 'Cactus Quants',
          url: 'https://cactuscompute.com/needle',
          provenance: ModelDataProvenance.official,
        ),
      ),
    ],
    story: 'Needle 3 de Cactus Compute es una micro-fundación de 8 a 29 MB especializada '
        'exclusivamente en tool calling, llamadas a funciones y extracción estructurada sin charla general.',
  ),
};
