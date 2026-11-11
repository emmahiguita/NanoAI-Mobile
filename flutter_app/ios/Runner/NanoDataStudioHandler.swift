import Flutter
import UIKit

/// Manejador de almacenamiento local y bases de datos SQLite en iOS sandbox:
/// Atiende los canales com.nanoai/data_studio y com.nanoai/automation_store.
internal final class NanoDataStudioHandler: NanoChannelHandler {
  private var studioChannel: FlutterMethodChannel?
  private var storeChannel: FlutterMethodChannel?
  private let databaseQueue = DispatchQueue(label: "dev.nanoai.sqlite", qos: .userInitiated)

  /// Mantiene el IPC de SQLite fuera del hilo que dibuja Flutter.
  func register(with messenger: FlutterBinaryMessenger) {
    studioChannel = FlutterMethodChannel(name: "com.nanoai/data_studio", binaryMessenger: messenger)
    studioChannel?.setMethodCallHandler { [weak self] (call, result) in
      guard let self else { return result(FlutterMethodNotImplemented) }
      self.databaseQueue.async {
        self.handleStudio(call: call) { value in DispatchQueue.main.async { result(value) } }
      }
    }

    storeChannel = FlutterMethodChannel(name: "com.nanoai/automation_store", binaryMessenger: messenger)
    storeChannel?.setMethodCallHandler { [weak self] (call, result) in
      guard let self else { return result(FlutterMethodNotImplemented) }
      self.databaseQueue.async {
        self.handleStore(call: call) { value in DispatchQueue.main.async { result(value) } }
      }
    }
  }

  func detach() {
    studioChannel?.setMethodCallHandler(nil)
    storeChannel?.setMethodCallHandler(nil)
    studioChannel = nil
    storeChannel = nil
  }

  private func documentsPath(filename: String) -> String {
    let docs = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
    return docs.appendingPathComponent(filename).path
  }

  /// Solo crea nombres SQLite válidos dentro del contenedor de la app.
  private func identifier(_ value: Any?) throws -> String {
    guard let name = value as? String,
          name.range(of: "^[A-Za-z_][A-Za-z0-9_]{0,63}$", options: .regularExpression) != nil else {
      throw NanoStoreDatabase.Failure.invalidInput
    }
    return name
  }

  /// Las bases importadas y el historial interno no se editan desde el Studio.
  private func isStudioWritable(_ path: String) -> Bool {
    let file = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
    let root = URL(fileURLWithPath: documentsPath(filename: "nano_data_studio.db"))
      .deletingLastPathComponent().resolvingSymlinksInPath()
    return file.deletingLastPathComponent().path == root.path &&
      file.pathExtension == "db" && file.lastPathComponent != "automation_store.db"
  }

  private func requireStudioWrite(_ path: String) throws {
    guard isStudioWritable(path) else { throw NanoStoreDatabase.Failure.invalidInput }
  }

  /// Valida los nombres y reporta errores reales de SQLite al editor de datos.
  private func handleStudio(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let defaultPath = documentsPath(filename: "nano_data_studio.db")
    let path = args["path"] as? String ?? defaultPath
    do {
      switch call.method {
      case "defaultDatabase":
        _ = try NanoStoreDatabase(path: defaultPath)
        result(defaultPath)

      case "demoDatabase":
        let demo = documentsPath(filename: "nano_demo_studio.db")
        let db = try NanoStoreDatabase(path: demo)
        try db.transaction {
          try db.write("CREATE TABLE IF NOT EXISTS nano_demo (id INTEGER PRIMARY KEY, categoria TEXT, valor REAL)")
          try db.write("INSERT OR IGNORE INTO nano_demo VALUES (1,'A',12),(2,'A',18),(3,'B',24)")
        }
        result(demo)

      case "createDatabase":
        let name = try identifier(args["name"]).lowercased()
        let created = documentsPath(filename: "\(name).db")
        try requireStudioWrite(created)
        _ = try NanoStoreDatabase(path: created)
        result(created)

      case "listTables":
        result(try NanoStoreDatabase.studioTables(path: path))

      case "query":
        guard let sql = args["sql"] as? String else { throw NanoStoreDatabase.Failure.invalidInput }
        result(try NanoStoreDatabase.studioQuery(path: path, sql: sql, writable: isStudioWritable(path)))

      case "createTable":
        try requireStudioWrite(path)
        let table = try identifier(args["table"])
        guard let columns = args["columns"] as? [[String: String]], !columns.isEmpty, columns.count <= 256 else {
          throw NanoStoreDatabase.Failure.invalidInput
        }
        let schema = try columns.map { column -> String in
          let name = try identifier(column["name"])
          let type = column["type"]?.uppercased() ?? "TEXT"
          guard ["TEXT", "INTEGER", "REAL", "BLOB", "NUMERIC"].contains(type) else {
            throw NanoStoreDatabase.Failure.invalidInput
          }
          return "\"\(name)\" \(type)"
        }.joined(separator: ", ")
        try NanoStoreDatabase(path: path).write("CREATE TABLE IF NOT EXISTS \"\(table)\" (\(schema))")
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "DATA_STUDIO", message: "SQLite no pudo completar la operación", details: nil))
    }
  }

  /// Atiende las claves del cliente Dart y conserva los nombres de versiones anteriores.
  private func handleStore(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    do {
      let db = try NanoStoreDatabase(path: documentsPath(filename: "automation_store.db"))
      switch call.method {
      case "loadAll", "get", "put", "section", "setSection":
        try db.write("CREATE TABLE IF NOT EXISTS kv_store (key TEXT PRIMARY KEY, value TEXT)")
        switch call.method {
        case "loadAll":
          var sections: [String: String] = [:]
          for row in try db.read("SELECT key,value FROM kv_store") {
            if let key = row["key"] as? String { sections[key] = row["value"] as? String }
          }
          result(sections)
        case "get", "section":
          let key = try NanoCanonicalStore.key(args["key"])
          result(try db.read("SELECT value FROM kv_store WHERE key=?", [key]).first?["value"])
        default:
          let key = try NanoCanonicalStore.key(args["key"])
          guard let value = (args["json"] ?? args["value"]) as? String, value.utf8.count <= 2_000_000 else {
            return result(false)
          }
          result(try db.write("INSERT OR REPLACE INTO kv_store (key,value) VALUES (?,?)", [key, value]) > 0)
        }
      case "canonicalMessageUpsert", "canonicalMessageList", "conversationCoverageRecord",
           "conversationCoverageList", "iosWebCanonicalAppend", "iosWebCanonicalPage":
        result(try NanoCanonicalStore(database: db).handle(call.method, args))
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "AUTOMATION_STORE", message: "SQLite no pudo completar la operación", details: nil))
    }
  }

}
