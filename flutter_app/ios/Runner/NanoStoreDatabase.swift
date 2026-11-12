import Dispatch
import Foundation
import SQLite3

/// Acceso SQLite con valores enlazados y errores explícitos para los canales iOS.
internal final class NanoStoreDatabase {
  enum Failure: Error { case invalidInput, database, corruptRow }

  private let handle: OpaquePointer
  private var studioDeadline = UInt64.max

  /// Abre la base existente y permite esperar brevemente a otro lector o escritor.
  init(path: String, writable: Bool = true, create: Bool = true) throws {
    var opened: OpaquePointer?
    let flags = writable ? SQLITE_OPEN_READWRITE | (create ? SQLITE_OPEN_CREATE : 0) : SQLITE_OPEN_READONLY
    guard sqlite3_open_v2(path, &opened, flags, nil) == SQLITE_OK,
          let database = opened else {
      if let opened { sqlite3_close(opened) }
      throw Failure.database
    }
    handle = database
    sqlite3_busy_timeout(handle, 1500)
  }

  deinit { sqlite3_close(handle) }

  /// Lista tablas y vistas sin crear una base al abrir un archivo importado.
  static func studioTables(path: String) throws -> [String] {
    let db = try NanoStoreDatabase(path: path, writable: false)
    return try db.read("""
      SELECT name FROM sqlite_master WHERE type IN ('table','view')
      AND name NOT LIKE 'sqlite_%' ORDER BY name
      """).compactMap { $0["name"] as? String }
  }

  /// Ejecuta SQL del Studio, acota la respuesta y bloquea acceso a otras bases.
  static func studioQuery(path: String, sql: String, writable: Bool) throws -> [String: Any] {
    guard !sql.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          sql.utf8.count <= 250_000, !sql.contains("\0") else { throw Failure.invalidInput }
    let db = try NanoStoreDatabase(path: path, writable: writable, create: false)
    sqlite3_limit(db.handle, SQLITE_LIMIT_LENGTH, 8_000_000)
    db.studioDeadline = DispatchTime.now().uptimeNanoseconds + 8_000_000_000
    sqlite3_progress_handler(db.handle, 1000, { pointer in
      guard let pointer else { return 1 }
      let database = Unmanaged<NanoStoreDatabase>.fromOpaque(pointer).takeUnretainedValue()
      return DispatchTime.now().uptimeNanoseconds >= database.studioDeadline ? 1 : 0
    }, Unmanaged.passUnretained(db).toOpaque())
    sqlite3_set_authorizer(db.handle, { _, action, first, second, _, _ in
      if action == SQLITE_ATTACH || action == SQLITE_DETACH { return SQLITE_DENY }
      if action == SQLITE_FUNCTION, let second,
         String(cString: second).lowercased() == "load_extension" { return SQLITE_DENY }
      if action == SQLITE_PRAGMA, let first,
         ["writable_schema", "temp_store_directory", "data_store_directory"].contains(String(cString: first).lowercased()) {
        return SQLITE_DENY
      }
      return SQLITE_OK
    }, nil)
    return try db.statement(sql, []) { stmt in
      let count = sqlite3_column_count(stmt)
      let columns = (0..<count).map { String(cString: sqlite3_column_name(stmt, $0)) }
      let mutates = sqlite3_stmt_readonly(stmt) == 0
      var rows: [[Any]] = []
      var truncated = false
      var bytes = 0
      var status = sqlite3_step(stmt)
      while status == SQLITE_ROW {
        var row: [Any] = []
        for index in 0..<count {
          switch sqlite3_column_type(stmt, index) {
          case SQLITE_INTEGER: row.append(sqlite3_column_int64(stmt, index)); bytes += 8
          case SQLITE_FLOAT: row.append(sqlite3_column_double(stmt, index)); bytes += 8
          case SQLITE_TEXT:
            let length = Int(sqlite3_column_bytes(stmt, index))
            bytes += length
            if bytes <= 4_000_000, let text = sqlite3_column_text(stmt, index) {
              row.append(String(decoding: UnsafeBufferPointer(start: text, count: length), as: UTF8.self))
            }
          case SQLITE_BLOB: row.append("<BLOB \(sqlite3_column_bytes(stmt, index)) bytes>"); bytes += 30
          default: row.append(NSNull()); bytes += 1
          }
        }
        if rows.count >= 5000 || bytes > 4_000_000 {
          truncated = true
          // RETURNING puede devolver más filas que la vista. Confirma la ejecución
          // antes de presentar el cambio como aplicado.
          while mutates && status == SQLITE_ROW { status = sqlite3_step(stmt) }
          break
        }
        rows.append(row)
        status = sqlite3_step(stmt)
      }
      guard (truncated && !mutates) || status == SQLITE_DONE else { throw Failure.database }
      var result: [String: Any] = ["columns": columns, "rows": rows, "truncated": truncated, "path": path]
      if mutates { result["affectedRows"] = Int(sqlite3_changes(db.handle)) }
      return result
    }
  }

  /// Ejecuta una escritura y devuelve cuántas filas se modificaron realmente.
  @discardableResult
  func write(_ sql: String, _ values: [Any] = []) throws -> Int {
    try statement(sql, values) { stmt in
      guard sqlite3_step(stmt) == SQLITE_DONE else { throw Failure.database }
      return Int(sqlite3_changes(handle))
    }
  }

  /// Mantiene el orden SQL y propaga fallos ocurridos durante la lectura.
  func read(_ sql: String, _ values: [Any] = []) throws -> [[String: Any]] {
    try statement(sql, values) { stmt in
      var rows: [[String: Any]] = []
      while true {
        switch sqlite3_step(stmt) {
        case SQLITE_DONE:
          return rows
        case SQLITE_ROW:
          var row: [String: Any] = [:]
          for index in 0..<sqlite3_column_count(stmt) {
            let key = String(cString: sqlite3_column_name(stmt, index))
            if sqlite3_column_type(stmt, index) == SQLITE_INTEGER {
              row[key] = sqlite3_column_int64(stmt, index)
            } else if let value = sqlite3_column_text(stmt, index) {
              let length = Int(sqlite3_column_bytes(stmt, index))
              row[key] = String(decoding: UnsafeBufferPointer(start: value, count: length), as: UTF8.self)
            }
          }
          rows.append(row)
        default:
          throw Failure.database
        }
      }
    }
  }

  /// Un lote Web se confirma completo o queda disponible para reintentar.
  func transaction<T>(_ operation: () throws -> T) throws -> T {
    try write("BEGIN IMMEDIATE")
    do {
      let value = try operation()
      try write("COMMIT")
      return value
    } catch {
      _ = try? write("ROLLBACK")
      throw error
    }
  }

  /// Prepara una única instrucción y copia los textos antes de liberar sus búferes.
  private func statement<T>(
    _ sql: String, _ values: [Any], _ operation: (OpaquePointer) throws -> T
  ) throws -> T {
    var prepared: OpaquePointer?
    let prepareStatus = sql.withCString { start in
      var tail: UnsafePointer<CChar>?
      let status = sqlite3_prepare_v2(handle, start, -1, &prepared, &tail)
      guard status == SQLITE_OK, let tail, tail.pointee != 0 else { return status }
      let trailing = String(cString: tail).replacingOccurrences(
        of: #"(?s)/\*.*?\*/|--[^\r\n]*"#, with: "", options: .regularExpression
      )
      return trailing.allSatisfy { $0.isWhitespace || $0 == ";" } ? SQLITE_OK : SQLITE_ERROR
    }
    guard prepareStatus == SQLITE_OK, let stmt = prepared else {
      if let prepared { sqlite3_finalize(prepared) }
      throw Failure.database
    }
    defer { sqlite3_finalize(stmt) }
    guard sqlite3_bind_parameter_count(stmt) == values.count else { throw Failure.invalidInput }
    for (offset, value) in values.enumerated() {
      let index = Int32(offset + 1)
      let status: Int32
      if let text = value as? String {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        status = text.withCString { sqlite3_bind_text(stmt, index, $0, Int32(text.utf8.count), transient) }
      } else if let number = value as? NSNumber {
        status = sqlite3_bind_int64(stmt, index, number.int64Value)
      } else {
        throw Failure.invalidInput
      }
      guard status == SQLITE_OK else { throw Failure.database }
    }
    return try operation(stmt)
  }
}
