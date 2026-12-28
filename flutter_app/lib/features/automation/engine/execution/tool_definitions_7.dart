// tool_definitions_7.dart — Definiciones canónicas de catálogo comercial, citas y memoria.
//
// QUÉ HACE:
// Declara en [ToolRegistry] las herramientas `catalog.search`, `catalog.getPrice`,
// `inventory.check`, `calendar.available`, `calendar.book`, `memory.get` y `memory.save`.
//
// CÓMO FUNCIONA:
// Parte de `tool_registry.dart` con riesgos, timeouts y sintaxis JSON estructurada
// para que el motor ReAct y PolicyEngine las gobiernen sin simulaciones.
//
// POR QUÉ EXISTE:
// Mantiene cada archivo de definiciones bajo el límite estricto de 200 líneas (SRP).
part of 'tool_registry.dart';

const _toolDefinitions7 = <ToolDefinition>[
  ToolDefinition(
    name: 'catalog.search',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Buscar productos o servicios reales en el catálogo de Nano Negocios',
    promptSyntax: '{"tool":"catalog.search","args":{"query":"<texto o vacio>"}}',
  ),
  ToolDefinition(
    name: 'catalog.getPrice',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Consultar precio oficial y variantes de un producto o servicio real',
    promptSyntax: '{"tool":"catalog.getPrice","args":{"product":"<nombre o sku>"}}',
  ),
  ToolDefinition(
    name: 'inventory.check',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Verificar existencias reales o disponibilidad de un ítem del catálogo',
    promptSyntax: '{"tool":"inventory.check","args":{"product":"<nombre o sku>"}}',
  ),
  ToolDefinition(
    name: 'calendar.available',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Consultar horario comercial y citas ya agendadas para una fecha',
    promptSyntax: '{"tool":"calendar.available","args":{"date":"YYYY-MM-DD"}}',
  ),
  ToolDefinition(
    name: 'calendar.book',
    risk: ToolRisk.externalWrite,
    requiresConfirmation: true,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Agendar y persistir una cita verificando conflictos de horario',
    promptSyntax:
        '{"tool":"calendar.book","args":{"date":"YYYY-MM-DD","time":"HH:MM","client":"<nombre>","service":"<motivo>"}}',
  ),
  ToolDefinition(
    name: 'memory.get',
    risk: ToolRisk.read,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Consultar hechos persistidos previamente en la memoria del bot',
    promptSyntax: '{"tool":"memory.get","args":{"key":"<clave o filtro>"}}',
  ),
  ToolDefinition(
    name: 'memory.save',
    risk: ToolRisk.device,
    requiresConfirmation: false,
    irreversible: false,
    timeout: Duration(seconds: 10),
    description: 'Guardar un hecho o tema visto en la memoria persistente local',
    promptSyntax: '{"tool":"memory.save","args":{"key":"<clave>","value":"<valor>"}}',
  ),
];
