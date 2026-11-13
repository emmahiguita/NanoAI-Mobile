import Foundation

extension NanoPersonalStore {
  private static var exampleColumns: String {
    "e.id, e.persona_key AS personaKey, e.body, e.incoming_text AS incomingText, e.tone_json AS toneJson, e.source"
  }

  /// Indexa solo lo que dijo el contacto para no confundir evidencia con respuesta.
  func createExampleTable() throws {
    try db.write("""
      CREATE TABLE IF NOT EXISTS persona_examples (
        id INTEGER PRIMARY KEY AUTOINCREMENT, persona_key TEXT NOT NULL, body TEXT NOT NULL,
        incoming_text TEXT NOT NULL, tone_json TEXT NOT NULL, source TEXT NOT NULL
      )
      """)
    try db.write("CREATE INDEX IF NOT EXISTS persona_examples_by_scope ON persona_examples (persona_key,id DESC)")
    try db.write("CREATE VIRTUAL TABLE IF NOT EXISTS persona_examples_fts USING fts4(incoming_text, tokenize=unicode61)")
    try db.write("""
      CREATE TRIGGER IF NOT EXISTS persona_examples_index_insert AFTER INSERT ON persona_examples
      BEGIN
        INSERT INTO persona_examples_fts (docid,incoming_text) VALUES (NEW.id,NEW.incoming_text);
      END
      """)
    try db.write("""
      CREATE TRIGGER IF NOT EXISTS persona_examples_index_delete AFTER DELETE ON persona_examples
      BEGIN
        DELETE FROM persona_examples_fts WHERE docid=OLD.id;
      END
      """)
    try db.write("""
      CREATE TRIGGER IF NOT EXISTS persona_examples_index_update AFTER UPDATE OF incoming_text ON persona_examples
      BEGIN
        DELETE FROM persona_examples_fts WHERE docid=OLD.id;
        INSERT INTO persona_examples_fts (docid,incoming_text) VALUES (NEW.id,NEW.incoming_text);
      END
      """)
  }

  /// Mantiene el mismo paginado y los mismos identificadores que la UI de Frases.
  func handleExamples(_ method: String, _ args: Row) throws -> Any {
    switch method {
    case "exampleAdd":
      return try insertExample(args)
    case "exampleList":
      let scope = args["scopeKey"] as? String ?? ""
      let predicate = scope.isEmpty ? "" : "WHERE e.persona_key=?"
      var values: [Any] = scope.isEmpty ? [] : [scope]
      values += Self.page(args, defaultLimit: 200)
      return try db.read("SELECT \(Self.exampleColumns) FROM persona_examples e \(predicate) ORDER BY e.id DESC LIMIT ? OFFSET ?", values)
    case "exampleDelete":
      return try db.write("DELETE FROM persona_examples WHERE id=?", [Self.number(args["id"])]) == 1
    case "exampleUpdate":
      let id = Self.number(args["id"])
      var values = try exampleBody(args)
      if let scope = args["scopeKey"] {
        values += [try Self.key(scope, limit: 80), id]
        return try db.write("UPDATE persona_examples SET body=?, incoming_text=?, tone_json=?, persona_key=? WHERE id=?", values) == 1
      }
      values.append(id)
      return try db.write("UPDATE persona_examples SET body=?, incoming_text=?, tone_json=? WHERE id=?", values) == 1
    default: return try searchExamples(args)
    }
  }

  /// Guarda la respuesta observada y su procedencia; el trigger actualiza el FTS.
  func insertExample(_ args: Row) throws -> Int64 {
    let scope = try Self.key(args["personaKey"], limit: 80)
    let source = try Self.text(args["source"] ?? "", limit: 200)
    let values = try [scope] + exampleBody(args) + [source]
    try db.write("INSERT INTO persona_examples (persona_key, body, incoming_text, tone_json, source) VALUES (?, ?, ?, ?, ?)", values)
    return try insertedID()
  }

  /// Valida cuerpo y metadata en la misma frontera al editar o crear.
  private func exampleBody(_ args: Row) throws -> [Any] {
    let body = try Self.key(args["body"], limit: 2_000)
    let incoming = try Self.text(args["incomingText"] ?? "", limit: 2_000)
    let metadata = try Self.json(Self.object(args["toneJson"] ?? "{}", limit: 4_000), limit: 4_000)
    return [body, incoming, metadata]
  }

  /// Busca primero pares pertinentes, luego estilo verificado del ámbito autorizado.
  private func searchExamples(_ args: Row) throws -> [Row] {
    let query = try Self.text(args["query"] ?? "", limit: 20_000)
    let scope = try Self.key(args["scopeKey"] ?? "owner", limit: 80)
    let role = try Self.key(args["roleKey"] ?? "role:personal", limit: 80)
    let limit = min(40, max(1, Self.number(args["limit"], fallback: 4)))
    let tokens = query.components(separatedBy: CharacterSet.alphanumerics.inverted)
      .lazy.filter { !$0.isEmpty }.prefix(8)
    guard !tokens.isEmpty else { return [] }
    let match = tokens.map { "\"\($0)\"" }.joined(separator: " OR ")
    let filter = """
      e.persona_key IN (?, ?, 'owner')
      AND COALESCE(json_extract(e.tone_json,'$.enabled'),'true') NOT IN ('false',0)
      AND lower(e.source) NOT LIKE '%nano%' AND lower(e.source) NOT LIKE '%assistant%'
      AND lower(e.source) <> 'generated'
      AND (e.source='manual' OR json_extract(e.tone_json,'$.ownerVerified')='true'
           OR json_extract(e.tone_json,'$.kind')='template')
      ORDER BY CASE WHEN e.persona_key=? THEN 0 WHEN e.persona_key=? THEN 1 ELSE 2 END, e.id DESC LIMIT ?
      """
    var rows = try db.read("""
      SELECT \(Self.exampleColumns) FROM persona_examples_fts f JOIN persona_examples e ON e.id=f.docid
      WHERE f.incoming_text MATCH ? AND e.incoming_text <> '' AND \(filter)
      """, [match, scope, role, scope, role, limit])
    if rows.count < limit {
      rows += try db.read("SELECT \(Self.exampleColumns) FROM persona_examples e WHERE e.incoming_text='' AND \(filter)",
                          [scope, role, scope, role, limit - Int64(rows.count)])
    }
    return rows
  }
}
