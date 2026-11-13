import Foundation

extension NanoPersonalStore {
  private static var memoryKinds: Set<String> {
    ["stablePreference", "stableRelationshipFact", "businessFact", "episodicMemory", "temporaryFact", "stylePreference"]
  }

  /// Separa estado interno de memorias editables y conserva índices de paginación.
  func createMemoryTables() throws {
    try db.write("""
      CREATE TABLE IF NOT EXISTS personal_memories (
        id INTEGER PRIMARY KEY AUTOINCREMENT, scope_key TEXT NOT NULL, fact_key TEXT NOT NULL,
        value TEXT NOT NULL, kind TEXT NOT NULL, observed_at INTEGER NOT NULL, metadata TEXT NOT NULL
      )
      """)
    try db.write("CREATE INDEX IF NOT EXISTS personal_memories_by_scope ON personal_memories (scope_key,observed_at DESC,id DESC)")
    try db.write("""
      CREATE TABLE IF NOT EXISTS personal_turn_states (
        id INTEGER PRIMARY KEY AUTOINCREMENT, scope_key TEXT NOT NULL UNIQUE,
        value TEXT NOT NULL, observed_at INTEGER NOT NULL
      )
      """)
  }

  /// Devuelve filas editables y estado por separado con la forma del repositorio Dart.
  func handleMemories(_ method: String, _ args: Row) throws -> Any? {
    switch method {
    case "personalMemorySave":
      return try saveMemory(Self.object(args["json"], limit: 15_000))
    case "personalMemoryDelete":
      return try db.write("DELETE FROM personal_memories WHERE id=?", [Self.number(args["id"])]) == 1
    case "personalMemoryList":
      let scope = args["scopeKey"] as? String ?? ""
      let predicate = scope.isEmpty ? "" : "WHERE scope_key IN (?, 'owner')"
      var values: [Any] = scope.isEmpty ? [] : [scope]
      values += Self.page(args, defaultLimit: 100)
      return try db.read("""
        SELECT id, scope_key AS scopeKey, fact_key AS key, value, kind, observed_at AS observedAt, metadata
        FROM personal_memories \(predicate) ORDER BY observed_at DESC,id DESC LIMIT ? OFFSET ?
        """, values)
    case "personalTurnStateGet":
      let scope = try Self.key(args["scopeKey"], limit: 200)
      return try db.read("""
        SELECT id, scope_key AS scopeKey, 'turnState' AS key, value,
        'personalTurnState' AS kind, observed_at AS observedAt, '{}' AS metadata
        FROM personal_turn_states WHERE scope_key=?
        """, [scope]).first
    default:
      return try upsertTurnState(args)
    }
  }

  /// El guardado valida caducidad y actualiza solo IDs de memorias editables.
  func saveMemory(_ row: Row) throws -> Int64 {
    let scope = try Self.key(row["scopeKey"] ?? "owner", limit: 200)
    let key = try Self.key(row["key"], limit: 120)
    let value = try Self.key(row["value"], limit: 2_000)
    let kind = try Self.key(row["kind"], limit: 40)
    let observed = Self.number(row["observedAt"], fallback: Self.now)
    let metadata = row["metadata"] as? Row ?? [:]
    let expiresAt = Self.number(metadata["expiresAt"], fallback: Int64(metadata["expiresAt"] as? String ?? "") ?? 0)
    guard Self.memoryKinds.contains(kind), observed > 0, kind != "temporaryFact" || expiresAt > observed
    else { throw NanoStoreDatabase.Failure.invalidInput }
    let values: [Any] = [scope, key, value, kind, observed, try Self.json(metadata, limit: 4_000)]
    let id = Self.number(row["id"])
    if id > 0 {
      guard try db.write("UPDATE personal_memories SET scope_key=?,fact_key=?,value=?,kind=?,observed_at=?,metadata=? WHERE id=?", values + [id]) == 1
      else { throw NanoStoreDatabase.Failure.invalidInput }
      return id
    }
    try db.write("INSERT INTO personal_memories (scope_key,fact_key,value,kind,observed_at,metadata) VALUES (?,?,?,?,?,?)", values)
    return try insertedID()
  }

  /// Solo existe una fila por conversación y una observación vieja no pisa la reciente.
  private func upsertTurnState(_ args: Row) throws -> Int64 {
    let scope = try Self.key(args["scopeKey"], limit: 200)
    let value = try Self.key(args["value"], limit: 12_000)
    let observed = Self.number(args["observedAt"], fallback: Self.now)
    guard observed > 0 else { throw NanoStoreDatabase.Failure.invalidInput }
    try db.write("""
      INSERT INTO personal_turn_states (scope_key,value,observed_at) VALUES (?,?,?)
      ON CONFLICT(scope_key) DO UPDATE SET value=excluded.value,observed_at=excluded.observed_at
      WHERE excluded.observed_at >= personal_turn_states.observed_at
      """, [scope, value, observed])
    guard let id = try db.read("SELECT id FROM personal_turn_states WHERE scope_key=?", [scope]).first?["id"] as? Int64
    else { throw NanoStoreDatabase.Failure.database }
    return id
  }
}
