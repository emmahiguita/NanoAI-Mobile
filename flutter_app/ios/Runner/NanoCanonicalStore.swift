import Foundation

/// Almacena mensajes y cobertura en la base privada compartida con Flutter.
internal final class NanoCanonicalStore {
  private let db: NanoStoreDatabase

  /// El esquema se añade a la base existente y conserva las secciones anteriores.
  init(database: NanoStoreDatabase) throws {
    db = database
    try db.write("""
      CREATE TABLE IF NOT EXISTS canonical_messages (
        conversation_id TEXT NOT NULL, provider TEXT NOT NULL, event_id TEXT NOT NULL,
        occurred_at_ms INTEGER NOT NULL, web_account TEXT NOT NULL, payload TEXT NOT NULL,
        PRIMARY KEY (conversation_id, provider, event_id)
      )
      """)
    try db.write("""
      CREATE INDEX IF NOT EXISTS canonical_by_time
      ON canonical_messages (conversation_id, occurred_at_ms DESC, event_id DESC)
      """)
    try db.write("""
      CREATE TABLE IF NOT EXISTS conversation_coverage (
        conversation_id TEXT NOT NULL, provider TEXT NOT NULL, from_ms INTEGER NOT NULL,
        to_ms INTEGER NOT NULL, gap_before INTEGER NOT NULL,
        PRIMARY KEY (conversation_id, provider, from_ms)
      )
      """)
}
  /// Sirve los mismos contratos canónicos que lee el contexto compartido.
  func handle(_ method: String, _ args: [String: Any]) throws -> Any? {
    switch method {
    case "canonicalMessageUpsert":
      return try upsert(args)
    case "canonicalMessageList":
      let conversation = try Self.key(args["conversationId"])
      let count = Self.limit(args["limit"], max: 1000)
      return try messages("""
        SELECT payload FROM canonical_messages WHERE conversation_id=? AND web_account IN ('',?)
        ORDER BY occurred_at_ms DESC, event_id DESC, provider DESC LIMIT ?
        """, [conversation, Self.webAccount(for: conversation) ?? "", count]).reversed().map { $0 }
    case "conversationCoverageRecord":
      let from = Self.number(args["fromMs"])
      let to = Self.number(args["toMs"])
      try recordCoverage(Self.key(args["conversationId"]), Self.key(args["provider"]),
                         from, to, (args["gapBefore"] as? Bool) ?? true)
      return true
    case "conversationCoverageList":
      let rows = try db.read("""
        SELECT provider, from_ms AS fromMs, to_ms AS toMs, gap_before AS gapBefore
        FROM conversation_coverage WHERE conversation_id=?
        ORDER BY from_ms DESC LIMIT 2000
        """, [try Self.key(args["conversationId"])])
      return rows.reversed().enumerated().map { offset, row -> [String: Any] in
        var typed = row
        typed["gapBefore"] = (row["gapBefore"] as? Int64) == 1 || (offset == 0 && rows.count == 2000)
        return typed
      }
    case "iosWebCanonicalAppend":
      let (alias, account) = try Self.webScope(args)
      let chat = try Self.key(args["chat"])
      guard let rows = args["rows"] as? [[String: Any]], rows.count <= 200 else {
        throw NanoStoreDatabase.Failure.invalidInput
      }
      return try db.transaction {
        let previous = try db.read("""
          SELECT event_id FROM canonical_messages WHERE conversation_id=? AND web_account=?
          AND provider='whatsapp_web' LIMIT 1
          """, [alias, account]).first?["event_id"] as? String
        guard previous == nil || Self.eventChat(previous) == chat else {
          throw NanoStoreDatabase.Failure.invalidInput
        }
        for row in rows {
          guard row["conversationId"] as? String == alias,
                Self.eventChat(row["providerMessageId"] as? String) == chat else {
            throw NanoStoreDatabase.Failure.invalidInput
          }
          _ = try upsert(row, webAccount: account)
        }
        let times = rows.map { Self.number($0["occurredAtMs"]) }
        if let from = times.min(), let to = times.max() {
          try recordCoverage(alias, "whatsapp_web", from, to, (args["gapBefore"] as? Bool) ?? true)
        }
        return rows.count
      }
    case "iosWebCanonicalPage":
      return try webPage(args)
    default:
      return nil
    }
  }

  /// Una observación parcial no reduce una ventana ya confirmada desde el mismo inicio.
  private func recordCoverage(_ conversation: String, _ provider: String, _ from: Int64, _ to: Int64, _ gap: Bool) throws {
    guard from > 0, to >= from else { throw NanoStoreDatabase.Failure.invalidInput }
    try db.write("""
      INSERT INTO conversation_coverage (conversation_id,provider,from_ms,to_ms,gap_before) VALUES (?,?,?,?,?)
      ON CONFLICT(conversation_id,provider,from_ms) DO UPDATE SET
        to_ms=MAX(to_ms,excluded.to_ms), gap_before=MIN(gap_before,excluded.gap_before)
      """, [conversation, provider, from, to, gap ? 1 : 0])
  }

  /// Conserva la identidad por fuente y el contenido capturado por una sesión Web verificada.
  private func upsert(_ row: [String: Any], webAccount: String = "") throws -> Bool {
    let conversation = try Self.key(row["conversationId"])
    let provider = try Self.key(row["provider"])
    let canonicalId = try Self.key(row["id"])
    let providerId = (row["providerMessageId"] as? String) ?? ""
    let eventId = providerId.isEmpty ? canonicalId : try Self.key(providerId)
    let at = Self.number(row["occurredAtMs"])
    let body = (row["body"] as? String) ?? ""
    if !webAccount.isEmpty {
      guard provider == "whatsapp_web", at > 0,
            row["direction"] as? String == (providerId.hasPrefix("true_") ? "outbound" : "inbound") else {
        throw NanoStoreDatabase.Failure.invalidInput
      }
    }
    guard body.utf16.count <= 16000 else { throw NanoStoreDatabase.Failure.invalidInput }
    let payload = try JSONSerialization.data(withJSONObject: row)
    guard payload.count <= 96_000 else { throw NanoStoreDatabase.Failure.invalidInput }
    let changed = try db.write("""
      INSERT INTO canonical_messages (conversation_id,provider,event_id,occurred_at_ms,web_account,payload)
      VALUES (?,?,?,?,?,?)
      ON CONFLICT(conversation_id,provider,event_id) DO UPDATE SET
        occurred_at_ms=excluded.occurred_at_ms, web_account=excluded.web_account, payload=excluded.payload
      WHERE (canonical_messages.web_account='' OR canonical_messages.web_account=excluded.web_account)
        AND (canonical_messages.web_account<>excluded.web_account OR canonical_messages.payload<>excluded.payload)
      """, [conversation, provider, eventId, at, webAccount, String(decoding: payload, as: UTF8.self)])
    if changed == 0, !webAccount.isEmpty {
      let owner = try db.read("SELECT web_account FROM canonical_messages WHERE conversation_id=? AND provider=? AND event_id=?",
                              [conversation, provider, eventId]).first?["web_account"] as? String
      guard owner == webAccount else { throw NanoStoreDatabase.Failure.invalidInput }
    }
    return changed > 0
  }

  /// El cursor usa el mismo ID efectivo que el orden SQL y la página de Flutter.
  private func webPage(_ args: [String: Any]) throws -> [String: Any] {
    let (conversation, account) = try Self.webScope(args)
    let count = Self.limit(args["limit"], max: 200)
    var values: [Any] = [conversation, account]
    var cursor = ""
    if args["beforeMs"] != nil || args["beforeId"] != nil {
      let before = Self.number(args["beforeMs"])
      guard before > 0 else { throw NanoStoreDatabase.Failure.invalidInput }
      values += [before, before, try Self.key(args["beforeId"])]
      cursor = "AND (occurred_at_ms<? OR (occurred_at_ms=? AND event_id<?))"
    }
    values.append(count + 1)
    let rows = try messages("""
      SELECT payload FROM canonical_messages
      WHERE conversation_id=? AND web_account=? AND provider='whatsapp_web' \(cursor)
      ORDER BY occurred_at_ms DESC, event_id DESC LIMIT ?
      """, values)
    return [
      "rows": rows.prefix(count).map { row -> [String: Any] in
        [
          "eventId": (row["providerMessageId"] as? String) ?? "",
          "body": (row["body"] as? String) ?? "",
          "sender": (row["sender"] as? String) ?? "",
          "atMs": Self.number(row["occurredAtMs"]),
          "isSelf": (row["direction"] as? String) == "outbound"
        ]
      },
      "hasMore": rows.count > count
    ]
  }

  /// Una fila corrupta no se presenta como conversación vacía.
  private func messages(_ sql: String, _ values: [Any]) throws -> [[String: Any]] {
    try db.read(sql, values).map { row in
      guard let payload = row["payload"] as? String,
            let decoded = try JSONSerialization.jsonObject(with: Data(payload.utf8)) as? [String: Any] else {
        throw NanoStoreDatabase.Failure.corruptRow
      }
      return decoded
    }
  }

  /// Lee el JID capturado en el ID del nodo de WhatsApp Web.
  private static func eventChat(_ event: String?) -> String? {
    guard let parts = event?.split(separator: "_", maxSplits: 2), parts.count == 3,
          parts[0] == "true" || parts[0] == "false" else { return nil }
    return String(parts[1])
  }

  /// Limita entradas de canal y evita claves vacías o embebidas con NUL.
  static func key(_ value: Any?) throws -> String {
    guard let key = value as? String, !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          key.utf8.count <= 1000, !key.contains("\0") else {
      throw NanoStoreDatabase.Failure.invalidInput
    }
    return key
  }

  private static func number(_ value: Any?) -> Int64 { (value as? NSNumber)?.int64Value ?? 0 }
  private static func limit(_ value: Any?, max: Int) -> Int {
    min(max, Swift.max(1, (value as? NSNumber)?.intValue ?? 200))
  }
}
