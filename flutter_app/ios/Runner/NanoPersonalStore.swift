import Foundation

/// Implementa los métodos de Nano Personal en la misma base SQLite del historial.
internal struct NanoPersonalStore {
  let db: NanoStoreDatabase
  typealias Row = [String: Any]
  static let methods: Set<String> = [
    "personaUpsert", "personaList", "relationshipUpsert", "relationshipList",
    "relationshipDelete", "relationshipBindScope", "exampleAdd", "exampleList",
    "exampleDelete", "exampleUpdate", "exampleSearch", "personalMemorySave",
    "personalMemoryDelete", "personalMemoryList", "personalTurnStateGet",
    "personalTurnStateUpsert", "personalLearningObserve", "personalLearningClear",
    "personalizationImport", "personalizationSummary", "personalizationDeleteBatch",
    "personalizationHistory"
  ]

  /// Crea los esquemas del módulo sin alterar las tablas canónicas existentes.
  init(database: NanoStoreDatabase) throws {
    db = database
    try db.write("""
      CREATE TABLE IF NOT EXISTS persona_profiles (
        persona_key TEXT PRIMARY KEY NOT NULL, display_name TEXT NOT NULL, facts_json TEXT NOT NULL
      )
      """)
    try db.write("""
      CREATE TABLE IF NOT EXISTS relationship_profiles (
        relationship_key TEXT PRIMARY KEY NOT NULL, display_name TEXT NOT NULL, facts_json TEXT NOT NULL
      )
      """)
    try createExampleTable()
    try createMemoryTables()
    try createImportTables()
  }

  /// Traduce el contrato Dart sin usar identificadores SQL recibidos del canal.
  func handle(_ method: String, _ args: Row) throws -> Any? {
    switch method {
    case "personaList":
      return try db.read("SELECT persona_key AS personaKey, display_name AS displayName, facts_json AS factsJson FROM persona_profiles ORDER BY persona_key")
    case "relationshipList":
      return try db.read("SELECT relationship_key AS relationshipKey, display_name AS displayName, facts_json AS factsJson FROM relationship_profiles ORDER BY relationship_key")
    case "personaUpsert", "relationshipUpsert":
      return try upsertProfile(args, relationship: method == "relationshipUpsert")
    case "relationshipDelete":
      return try db.write("DELETE FROM relationship_profiles WHERE relationship_key=?", [Self.key(args["relationshipKey"], limit: 200)]) > 0
    case "relationshipBindScope": return try bindScope(args)
    case "exampleAdd", "exampleList", "exampleDelete", "exampleUpdate", "exampleSearch":
      return try handleExamples(method, args)
    case "personalMemorySave", "personalMemoryDelete", "personalMemoryList", "personalTurnStateGet", "personalTurnStateUpsert":
      return try handleMemories(method, args)
    default: return try handleImportOrLearning(method, args)
    }
  }

  /// Persiste los hechos y devuelve la fila real que Dart usa como confirmación.
  private func upsertProfile(_ args: Row, relationship: Bool) throws -> Int64 {
    let column = relationship ? "relationship_key" : "persona_key"
    let table = relationship ? "relationship_profiles" : "persona_profiles"
    let profile = try Self.key(args[relationship ? "relationshipKey" : "personaKey"], limit: relationship ? 200 : 80)
    let name = try Self.text(args["displayName"], limit: 200)
    let facts = try Self.json(Self.object(args["factsJson"], limit: 20_000), limit: 20_000)
    try db.write("""
      INSERT INTO \(table) (\(column), display_name, facts_json) VALUES (?, ?, ?)
      ON CONFLICT(\(column)) DO UPDATE SET display_name=excluded.display_name, facts_json=excluded.facts_json
      """, [profile, name, facts])
    guard let id = try db.read("SELECT rowid FROM \(table) WHERE \(column)=?", [profile]).first?["rowid"] as? Int64
    else { throw NanoStoreDatabase.Failure.database }
    return id
  }

  /// Vincula una ficha previa a una sola identidad sin mezclar datos de dos chats.
  private func bindScope(_ args: Row) throws -> Bool {
    let old = try Self.key(args["oldKey"], limit: 200)
    let new = try Self.key(args["newKey"], limit: 80)
    let conversation = try Self.key(args["conversationId"], limit: 2000)
    guard old != "owner", !old.hasPrefix("role:"), !old.hasPrefix("contact:"),
          new.range(of: "^contact:[a-f0-9]{64}$", options: .regularExpression) != nil
    else { throw NanoStoreDatabase.Failure.invalidInput }
    return try db.transaction {
      guard let profile = try db.read("SELECT display_name, facts_json FROM relationship_profiles WHERE relationship_key=?", [old]).first,
            try db.read("SELECT 1 FROM relationship_profiles WHERE relationship_key=?", [new]).isEmpty
      else { return false }
      var facts = try Self.object(profile["facts_json"], limit: 20_000)
      facts["conversationId"] = conversation
      _ = try upsertProfile([
        "relationshipKey": new, "displayName": profile["display_name"] ?? "",
        "factsJson": Self.json(facts, limit: 20_000)
      ], relationship: true)
      try db.write("UPDATE persona_examples SET persona_key=? WHERE persona_key=?", [new, old])
      try db.write("UPDATE personal_memories SET scope_key=? WHERE scope_key=?", [new, old])
      try db.write("UPDATE personal_import_history SET scope_key=? WHERE scope_key=?", [new, old])
      return try db.write("DELETE FROM relationship_profiles WHERE relationship_key=?", [old]) == 1
    }
  }

  /// Acota texto preservando acentos y saltos de línea en hechos y ejemplos.
  static func text(_ value: Any?, limit: Int) throws -> String {
    guard let value = value as? String, value.utf16.count <= limit, !value.contains("\0")
    else { throw NanoStoreDatabase.Failure.invalidInput }
    return value
  }

  /// Rechaza claves vacías sin cambiar la identidad enviada por Dart.
  static func key(_ value: Any?, limit: Int) throws -> String {
    let value = try text(value, limit: limit)
    guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { throw NanoStoreDatabase.Failure.invalidInput }
    return value
  }

  /// Acepta solo objetos JSON para metadata y valida su tamaño antes de leerlos.
  static func object(_ value: Any?, limit: Int) throws -> Row {
    let raw = try text(value, limit: limit)
    guard let object = try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? Row
    else { throw NanoStoreDatabase.Failure.invalidInput }
    return object
  }

  /// Un formato estable permite buscar marcas de procedencia sin interpretar SQL.
  static func json(_ object: Row, limit: Int) throws -> String {
    let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    return try text(String(decoding: data, as: UTF8.self), limit: limit)
  }

  /// Convierte los números del codec y aplica límites de página iguales a Android.
  static func number(_ value: Any?, fallback: Int64 = -1) -> Int64 {
    (value as? NSNumber)?.int64Value ?? fallback
  }

  static func page(_ args: Row, defaultLimit: Int64) -> [Any] {
    [min(200, max(1, number(args["limit"], fallback: defaultLimit))), max(0, number(args["offset"]))]
  }

  /// Obtiene el ID de una inserción ejecutada en la misma conexión SQLite.
  func insertedID() throws -> Int64 {
    guard let id = try db.read("SELECT last_insert_rowid() AS id").first?["id"] as? Int64, id > 0
    else { throw NanoStoreDatabase.Failure.database }
    return id
  }

  static var now: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
}
