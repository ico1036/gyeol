import Darwin
import Foundation
import SQLite3

/// Construct only when the user has requested persistent history.
final class ConversationStore {
  private let model: String
  private let thread: String
  private let db: OpaquePointer

  private static func problem(_ detail: String) -> NSError {
    NSError(
      domain: "MoruCode.History", code: 1,
      userInfo: [NSLocalizedDescriptionKey: "대화 기록을 처리할 수 없습니다. " + detail])
  }

  private static func threadName(_ name: String) throws -> String {
    let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
      .precomposedStringWithCanonicalMapping
    guard !normalized.isEmpty, normalized.rangeOfCharacter(from: .controlCharacters) == nil else {
      throw problem("스레드 이름은 비어 있거나 제어 문자를 포함할 수 없습니다.")
    }
    return normalized
  }

  init(model: String, thread: String = "기본") throws {
    self.model = model
    self.thread = try Self.threadName(thread)
    let directory = ".moru-code"
    let file = "history.sqlite3"
    let unsafePath = Self.problem("기록 폴더와 파일의 권한 및 심볼릭 링크 여부를 확인하세요.")
    guard mkdir(directory, 0o700) == 0 || errno == EEXIST else { throw unsafePath }
    let dir = open(directory, O_DIRECTORY | O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
    guard dir >= 0 else { throw unsafePath }
    defer { close(dir) }
    var info = stat()
    guard fstat(dir, &info) == 0, info.st_uid == geteuid(), info.st_mode & 0o022 == 0
    else { throw unsafePath }
    // Keep private conversations out of ordinary git add operations.
    let ignore = openat(dir, ".gitignore", O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
    if ignore >= 0 {
      defer { close(ignore) }
      guard write(ignore, "*\n", 2) == 2 else { throw unsafePath }
    } else if errno != EEXIST {
      throw unsafePath
    }
    for suffix in ["-journal", "-wal", "-shm"] {
      if fstatat(dir, file + suffix, &info, AT_SYMLINK_NOFOLLOW) == 0 {
        guard info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1,
          info.st_uid == geteuid()
        else { throw unsafePath }
      } else if errno != ENOENT {
        throw unsafePath
      }
    }
    let fd = openat(dir, file, O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_RDWR | O_NONBLOCK, 0o600)
    guard fd >= 0 else { throw unsafePath }
    defer { close(fd) }
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_uid == geteuid(), info.st_nlink == 1, fchmod(fd, 0o600) == 0
    else { throw unsafePath }

    var handle: OpaquePointer?
    let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW
    guard sqlite3_open_v2(directory + "/" + file, &handle, flags, nil) == SQLITE_OK,
      let handle
    else {
      sqlite3_close(handle)
      throw unsafePath
    }
    db = handle
    sqlite3_busy_timeout(db, 2000)
    try execute("PRAGMA trusted_schema=OFF", [])
    try transaction {
      try execute(
        """
        CREATE TABLE IF NOT EXISTS threads (
            model TEXT NOT NULL, name TEXT NOT NULL, PRIMARY KEY(model, name)
        )
        """, [])
      try execute(
        """
        CREATE TABLE IF NOT EXISTS turns (
            id INTEGER PRIMARY KEY, model TEXT NOT NULL, thread TEXT NOT NULL DEFAULT '기본',
            question TEXT NOT NULL, answer TEXT NOT NULL
        )
        """, [])
      var hasThread = false
      try execute("SELECT 1 FROM pragma_table_info('turns') WHERE name = 'thread'", []) { _ in
        hasThread = true
      }
      if !hasThread {
        try execute("ALTER TABLE turns ADD COLUMN thread TEXT NOT NULL DEFAULT '기본'", [])
        try execute("INSERT OR IGNORE INTO threads SELECT DISTINCT model, thread FROM turns", [])
        try execute("DROP INDEX IF EXISTS by_model", [])
      }
      try execute("CREATE INDEX IF NOT EXISTS by_thread ON turns(model, thread, id)", [])
      try execute("INSERT OR IGNORE INTO threads(model, name) VALUES (?, ?)", [model, self.thread])
    }
  }

  deinit { sqlite3_close(db) }

  private func transaction(_ body: () throws -> Void) throws {
    try execute("BEGIN IMMEDIATE", [])
    do {
      try body()
      try execute("COMMIT", [])
    } catch {
      try? execute("ROLLBACK", [])
      throw error
    }
  }

  private func execute(_ sql: String, _ values: [String], row: (OpaquePointer) -> Void = { _ in })
    throws
  {
    var statement: OpaquePointer?
    func failure() -> NSError { Self.problem(String(cString: sqlite3_errmsg(db))) }
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement
    else { throw failure() }
    defer { sqlite3_finalize(statement) }
    let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    for (index, value) in values.enumerated() {
      guard
        sqlite3_bind_text(statement, Int32(index + 1), value, Int32(value.utf8.count), transient)
          == SQLITE_OK
      else { throw failure() }
    }
    while true {
      switch sqlite3_step(statement) {
      case SQLITE_ROW: row(statement)
      case SQLITE_DONE: return
      default: throw failure()
      }
    }
  }

  private func column(_ stmt: OpaquePointer, _ i: Int32) -> String {
    guard let p = sqlite3_column_text(stmt, i) else { return "" }
    let bytes = UnsafeBufferPointer(start: p, count: Int(sqlite3_column_bytes(stmt, i)))
    return String(decoding: bytes, as: UTF8.self)
  }

  func threads() throws -> [String] {
    var result: [String] = []
    try execute("SELECT name FROM threads WHERE model = ? ORDER BY rowid", [model]) { stmt in
      result.append(column(stmt, 0))
    }
    return result
  }

  func fork(to name: String) throws {
    let destination = try Self.threadName(name)
    try transaction {
      try execute("INSERT OR IGNORE INTO threads(model, name) VALUES (?, ?)", [model, destination])
      guard sqlite3_changes(db) == 1 else { throw Self.problem("이미 존재하는 스레드입니다.") }
      try execute(
        """
        INSERT INTO turns(model, thread, question, answer)
        SELECT model, ?, question, answer FROM turns
        WHERE model = ? AND thread = ? ORDER BY id
        """, [destination, model, thread])
    }
  }

  func append(user: String, answer: String) throws {
    try execute(
      "INSERT INTO turns(model, thread, question, answer) VALUES (?, ?, ?, ?)",
      [model, thread, user, answer])
  }

  func recent() throws -> [(String, String)] {
    var turns: [(String, String)] = []
    try execute(
      "SELECT question, answer FROM turns WHERE model = ? AND thread = ? ORDER BY id DESC LIMIT 4",
      [model, thread]
    ) { stmt in
      turns.append((column(stmt, 0), column(stmt, 1)))
    }
    return turns.reversed()
  }

  func clear() throws {
    try execute("DELETE FROM turns WHERE model = ? AND thread = ?", [model, thread])
  }
}
