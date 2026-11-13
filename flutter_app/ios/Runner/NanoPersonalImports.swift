import CryptoKit
import Foundation

extension NanoPersonalStore {
  /// Conserva importaciones revisadas y señales pasivas fuera de las memorias editables.
  func createImportTables() throws {
    try db.write("""
      CREATE TABLE IF NOT EXISTS personal_import_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT, batch_id TEXT NOT NULL UNIQUE, scope_key TEXT NOT NULL,
        body TEXT NOT NULL, observed_at INTEGER NOT NULL, metadata TEXT NOT NULL
      )
      """)
    try db.write("""
      CREATE TABLE IF NOT EXISTS personal_learning_observations (
        pattern TEXT PRIMARY KEY NOT NULL, response TEXT NOT NULL, expires_at INTEGER NOT NULL
      )
      """)
  }

  /// Responde operaciones del Estudio y del aprendizaje explícitamente autorizado.
  func handleImportOrLearning(_ method: String, _ args: Row) throws -> Any? {
    switch method {
    case "personalizationSummary": return try summary()
    case "personalizationImport": return try importBatch(Self.object(args["json"], limit: 4_000_000))
    case "personalizationDeleteBatch": return try deleteBatch(fingerprint(args["batchId"]))
    case "personalizationHistory":
      return try db.read("SELECT body FROM personal_import_history WHERE id=?", [Self.number(args["id"])]).first?["body"]
    case "personalLearningObserve": return try observe(args)
    case "personalLearningClear":
      let pattern = try Self.key(args["pattern"], limit: 2_000)
      try db.write("DELETE FROM personal_learning_observations WHERE pattern=?", [Self.digest(pattern)])
      return nil
    default: throw NanoStoreDatabase.Failure.invalidInput
    }
  }

  /// Importa un ámbito por lote, deduplica evidencias y revierte si una fila es inválida.
  private func importBatch(_ payload: Row) throws -> Row {
    let batch = try fingerprint(payload["batchId"])
    let scope = try Self.key(payload["scopeKey"] ?? "owner", limit: 80)
    let examples = try importRows(payload["examples"])
    let memories = try importRows(payload["memories"])
    guard (1...1_000).contains(examples.count + memories.count)
    else { throw NanoStoreDatabase.Failure.invalidInput }
    let history = try Self.text(payload["history"] ?? "", limit: 2_000_000)
    guard history.utf8.count <= 2_000_000 else { throw NanoStoreDatabase.Failure.invalidInput }
    return try db.transaction {
      var added = 0
      var duplicates = 0
      for row in examples {
        if try importExample(row, batch: batch, scope: scope) { added += 1 } else { duplicates += 1 }
      }
      for row in memories {
        if try importMemory(row, batch: batch, scope: scope) { added += 1 } else { duplicates += 1 }
      }
      if added > 0 {
        try saveHistory(batch: batch, scope: scope, history: history,
                        fileName: String((payload["fileName"] as? String ?? "").prefix(200)), added: added)
      }
      return ["added": added, "duplicates": duplicates, "batchId": batch]
    }
  }

  /// Valida la forma de la lista antes de aceptar datos de un archivo importado.
  private func importRows(_ value: Any?) throws -> [Row] {
    guard let value else { return [] }
    guard let rows = value as? [Row] else { throw NanoStoreDatabase.Failure.invalidInput }
    return rows
  }

  /// Solo enseña con respuestas confirmadas por el dueño o plantillas explícitas.
  private func importExample(_ row: Row, batch: String, scope: String) throws -> Bool {
    let rowScope = try Self.key(row["personaKey"] ?? "owner", limit: 80)
    var metadata = row["tone"] as? Row ?? [:]
    let kind = metadata["kind"] as? String ?? "paired"
    let source = row["source"] as? String ?? ""
    guard rowScope == scope, ["paired", "style", "template"].contains(kind),
          ["manual", "owner_import", "template"].contains(source),
          kind == "template" || metadata["ownerVerified"] as? String == "true"
    else { throw NanoStoreDatabase.Failure.invalidInput }
    let mark = try fingerprint(metadata["fingerprint"])
    guard try db.read("SELECT id FROM persona_examples WHERE persona_key=? AND json_extract(tone_json,'$.fingerprint')=? LIMIT 1", [scope, mark]).isEmpty else { return false }
    metadata["importBatch"] = batch
    metadata["enabled"] = "true"
    var args = row
    args["personaKey"] = scope
    args["toneJson"] = try Self.json(metadata, limit: 4_000)
    _ = try insertExample(args)
    return true
  }

  /// No permite que un ID importado sobreescriba una memoria manual existente.
  private func importMemory(_ row: Row, batch: String, scope: String) throws -> Bool {
    let rowScope = try Self.key(row["scopeKey"] ?? "owner", limit: 80)
    guard rowScope == scope else { throw NanoStoreDatabase.Failure.invalidInput }
    var metadata = row["metadata"] as? Row ?? [:]
    let mark = try fingerprint(metadata["fingerprint"])
    guard try db.read("SELECT id FROM personal_memories WHERE scope_key=? AND json_extract(metadata,'$.fingerprint')=? LIMIT 1", [scope, mark]).isEmpty else { return false }
    metadata["importBatch"] = batch
    metadata["enabled"] = "true"
    var entry = row
    entry["id"] = nil
    entry["metadata"] = metadata
    _ = try saveMemory(entry)
    return true
  }

  /// Registra solo evidencias añadidas, acumulando revisiones posteriores del mismo archivo.
  private func saveHistory(batch: String, scope: String, history: String, fileName: String, added: Int) throws {
    if let row = try db.read("SELECT scope_key, metadata FROM personal_import_history WHERE batch_id=?", [batch]).first {
      guard row["scope_key"] as? String == scope else { throw NanoStoreDatabase.Failure.invalidInput }
      var metadata = try Self.object(row["metadata"], limit: 4_000)
      metadata["accepted"] = Self.number(metadata["accepted"], fallback: 0) + Int64(added)
      try db.write("UPDATE personal_import_history SET metadata=? WHERE batch_id=?", [Self.json(metadata, limit: 4_000), batch])
      return
    }
    let metadata = try Self.json(["fileName": fileName, "importBatch": batch, "accepted": added], limit: 4_000)
    try db.write("INSERT INTO personal_import_history (batch_id,scope_key,body,observed_at,metadata) VALUES (?,?,?,?,?)",
                 [batch, scope, history, Self.now, metadata])
  }

  /// Revierte exclusivamente las filas con la identidad exacta del lote solicitado.
  private func deleteBatch(_ batch: String) throws -> Int {
    try db.transaction {
      let examples = try db.write("DELETE FROM persona_examples WHERE json_extract(tone_json,'$.importBatch')=?", [batch])
      let memories = try db.write("DELETE FROM personal_memories WHERE json_extract(metadata,'$.importBatch')=?", [batch])
      let history = try db.write("DELETE FROM personal_import_history WHERE batch_id=?", [batch])
      return examples + memories + history
    }
  }

  /// Cuenta evidencia real y entrega solo el catálogo de lotes, no sus mensajes.
  private func summary() throws -> Row {
    var counts = try db.read("""
      SELECT (SELECT COUNT(*) FROM persona_examples WHERE COALESCE(json_extract(tone_json,'$.kind'),'') <> 'template') AS examples,
      (SELECT COUNT(*) FROM persona_examples WHERE json_extract(tone_json,'$.kind')='template') AS templates,
      (SELECT COUNT(*) FROM relationship_profiles WHERE relationship_key NOT LIKE 'role:%') AS contacts,
      (SELECT COUNT(*) FROM personal_memories) AS memories
      """).first ?? [:]
    counts["batches"] = try db.read("SELECT id,batch_id AS batchId,observed_at AS atMs,metadata FROM personal_import_history ORDER BY observed_at DESC,id DESC LIMIT 100")
    counts["scopeKeys"] = try db.read("""
      SELECT persona_key AS scope FROM persona_examples UNION SELECT scope_key FROM personal_memories
      UNION SELECT scope_key FROM personal_import_history ORDER BY scope
      """).compactMap { $0["scope"] as? String }
    return counts
  }

  /// Dos observaciones iguales dentro del plazo permiten consolidar una frase.
  private func observe(_ args: Row) throws -> Int {
    let pattern = Self.digest(try Self.key(args["pattern"], limit: 2_000))
    let response = Self.digest(try Self.key(args["response"], limit: 2_000))
    let now = Self.now
    return try db.transaction {
      try db.write("DELETE FROM personal_learning_observations WHERE expires_at<=?", [now])
      if try db.read("SELECT response FROM personal_learning_observations WHERE pattern=?", [pattern]).first?["response"] as? String == response { return 2 }
      try db.write("""
        INSERT INTO personal_learning_observations (pattern,response,expires_at) VALUES (?,?,?)
        ON CONFLICT(pattern) DO UPDATE SET response=excluded.response,expires_at=excluded.expires_at
      """, [pattern, response, now + 1_209_600_000])
      try db.write("DELETE FROM personal_learning_observations WHERE pattern IN (SELECT pattern FROM personal_learning_observations ORDER BY expires_at DESC LIMIT -1 OFFSET 90)")
      return 1
    }
  }

  private func fingerprint(_ value: Any?) throws -> String {
    let value = try Self.key(value, limit: 64)
    guard value.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil
    else { throw NanoStoreDatabase.Failure.invalidInput }
    return value
  }

  /// Vincula claves a su fuente sin guardar texto de observación.
  static func digest(_ value: String) -> String {
    SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
  }
}
