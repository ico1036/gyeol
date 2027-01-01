import Darwin
import Foundation

private struct ToolFailure: LocalizedError, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
  var errorDescription: String? { description }
}

final class Session {
  private let root = URL(
    fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true
  )
  .resolvingSymlinksInPath()
  private let fm = FileManager.default
  private let yes: Bool
  private let test: [String]
  private var snapshots: [URL: String] = [:]
  private struct Edit {
    let path: String
    let before: String?
    let after: String
  }
  private var lastEdits: [String: Edit] = [:]
  private(set) var changed = Set<String>()
  private(set) var status: Int?
  private(set) var denied = false

  init(yes: Bool, test: [String]) {
    self.yes = yes
    self.test = test
  }

  func resetTurn() {
    changed.removeAll()
    status = nil
    denied = false
  }

  private func excluded(_ name: String) -> Bool {
    let lower = name.lowercased()
    return name.hasPrefix(".") || name.utf8.contains(0)
      || [
        "node_modules", "venv", "dist", "build", "__pycache__", "target", "pods",
        "deriveddata", "id_rsa", "id_ed25519",
      ].contains(lower)
      || [".pem", ".key", ".p12", ".env", ".pfx"].contains(where: lower.hasSuffix)
  }

  private func safe(_ path: String) throws -> URL {
    let parts = path.split(separator: "/").filter { $0 != "." }
    guard !path.hasPrefix("/"), !parts.isEmpty, !parts.contains("..") else {
      throw ToolFailure("프로젝트 상대 경로만 가능합니다.")
    }
    var item = root
    for part in parts {
      item.appendPathComponent(String(part), isDirectory: false)
      guard !excluded(String(part)), (try? fm.destinationOfSymbolicLink(atPath: item.path)) == nil
      else {
        throw ToolFailure("숨김 파일, 키, 빌드 폴더, 링크에는 접근할 수 없습니다.")
      }
    }
    guard item.resolvingSymlinksInPath().path.hasPrefix(root.path + "/") else {
      throw ToolFailure("프로젝트 바깥 경로입니다.")
    }
    return item
  }

  private func text(_ url: URL) throws -> String {
    let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    guard values.isRegularFile == true, (values.fileSize ?? Int.max) <= 512_000 else {
      throw ToolFailure("512KB 이하 일반 파일만 지원합니다.")
    }
    let data = try Data(contentsOf: url)
    guard !data.contains(0), let content = String(data: data, encoding: .utf8) else {
      throw ToolFailure("UTF-8 텍스트 파일만 읽을 수 있습니다.")
    }
    return content
  }

  private func scan(query: String? = nil) throws -> String {
    var rows: [String] = []
    var pending = [(root, "")]
    while let (directory, prefix) = pending.popLast() {
      let entries = try fm.contentsOfDirectory(
        at: directory,
        includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey],
        options: .skipsHiddenFiles)
      var children: [(URL, String)] = []
      for entry in entries.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        guard !excluded(entry.lastPathComponent),
          let meta = try? entry.resourceValues(forKeys: [
            .isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey,
          ]),
          meta.isSymbolicLink == false
        else { continue }
        let path = prefix + entry.lastPathComponent
        if meta.isDirectory == true {
          children.append((entry, path + "/"))
          continue
        }
        guard meta.isRegularFile == true else { continue }
        if let query {
          guard let file = try? text(entry) else { continue }
          for (i, line) in file.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .enumerated()
          where line.contains(query) {
            rows.append("\(path):\(i + 1) \(line.prefix(180))")
            if rows.count == 30 { return rows.joined(separator: "\n") }
          }
        } else {
          rows.append(path)
          if rows.count == 300 { return rows.joined(separator: "\n") }
        }
      }
      pending += children.reversed()
    }
    if rows.isEmpty { return query == nil ? "조회 가능한 파일이 0개입니다. 목록 조회가 완료되었습니다." : "일치 없음" }
    return rows.joined(separator: "\n")
  }

  private func preview(_ path: String, _ before: String, _ after: String) {
    let a = before.split(separator: "\n", omittingEmptySubsequences: false)
    let b = after.split(separator: "\n", omittingEmptySubsequences: false)
    let first = zip(a, b).prefix { $0.utf8.elementsEqual($1.utf8) }.count
    let last = zip(a.dropFirst(first).reversed(), b.dropFirst(first).reversed())
      .prefix { $0.utf8.elementsEqual($1.utf8) }.count
    print("--- \(path)\n+++ \(path)\n@@ \(first + 1)행부터 @@")
    for line in a[..<first].suffix(3) { print(" \(line)") }
    for line in a[first..<(a.count - last)] { print("-\(line)") }
    for line in b[first..<(b.count - last)] { print("+\(line)") }
    for line in b.suffix(last).prefix(3) { print(" \(line)") }
  }

  private func save(_ path: String, _ url: URL, _ proposed: String) throws -> String {
    let exists = fm.fileExists(atPath: url.path)
    let before = exists ? try text(url) : ""
    guard exists ? snapshots[url]?.utf8.elementsEqual(before.utf8) == true : snapshots[url] == nil
    else {
      throw ToolFailure("파일을 먼저 읽거나 변경된 파일을 다시 읽으세요.")
    }
    var content = proposed
    if before.hasSuffix("\n") && !content.hasSuffix("\n") { content += "\n" }
    guard content.utf8.count <= 512_000, !content.utf8.contains(0),
      !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      throw ToolFailure("비어 있거나 너무 큰 파일은 저장할 수 없습니다.")
    }
    if before.utf8.elementsEqual(content.utf8) { return "변경 없음" }
    preview(path, before, content)
    if !yes {
      print("이 변경을 적용할까요? [y/N] ", terminator: "")
      fflush(nil)
      let answer = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
      guard ["y", "yes", "응", "네"].contains(answer) else {
        denied = true
        return "사용자가 변경을 거절했습니다. 작업을 멈추세요."
      }
    }
    try store(path, url, replacing: exists ? before : nil, with: content)
    if changed.isEmpty { lastEdits.removeAll() }
    var original = exists ? before : nil
    if let previous = lastEdits[url.path], previous.after.utf8.elementsEqual(before.utf8) {
      original = previous.before
    }
    lastEdits[url.path] = Edit(path: path, before: original, after: content)
    snapshots[url] = content
    changed.insert(path)
    status = nil
    return "파일 저장 완료"
  }

  // Keep the temporary file inside the sandboxed destination directory.
  private func store(_ path: String, _ url: URL, replacing before: String?, with content: String)
    throws
  {
    guard try safe(path) == url else { throw ToolFailure("파일 경로가 변경되었습니다.") }
    let folder = url.deletingLastPathComponent()
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    let temp = folder.appendingPathComponent(".gyeol-" + UUID().uuidString)
    try Data(content.utf8).write(to: temp, options: .withoutOverwriting)
    defer { try? fm.removeItem(at: temp) }
    let mode =
      before != nil ? try fm.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int : nil
    try fm.setAttributes([.posixPermissions: (mode ?? 0o600) & 0o777], ofItemAtPath: temp.path)
    if let before {
      guard try safe(path) == url, try text(url).utf8.elementsEqual(before.utf8) else {
        throw ToolFailure("검토 중 파일이 변경되었습니다. 다시 읽으세요.")
      }
      guard rename(temp.path, url.path) == 0 else { throw ToolFailure("파일을 저장할 수 없습니다.") }
    } else if renamex_np(temp.path, url.path, UInt32(RENAME_EXCL)) != 0 {
      throw ToolFailure("대상 파일이 이미 있거나 만들 수 없습니다.")
    }
  }

  func undo() throws -> String {
    guard !lastEdits.isEmpty else { return "되돌릴 변경이 없습니다." }
    var restored: [String] = []
    var skipped: [String] = []
    for key in lastEdits.keys.sorted() {
      guard let edit = lastEdits[key] else { continue }
      do {
        let url = try safe(edit.path)
        guard url.path == key, try text(url).utf8.elementsEqual(edit.after.utf8) else {
          skipped.append(edit.path)
          continue
        }
        if let original = edit.before {
          try store(edit.path, url, replacing: edit.after, with: original)
        } else if unlink(url.path) != 0 {
          throw ToolFailure("새 파일을 제거할 수 없습니다.")
        }
        snapshots[url] = edit.before
        lastEdits[key] = nil
        restored.append(edit.path)
      } catch {
        skipped.append(edit.path + " (" + error.localizedDescription + ")")
      }
    }
    resetTurn()
    var summary =
      restored.isEmpty ? "되돌린 파일이 없습니다." : "되돌린 파일 › " + restored.joined(separator: ", ")
    if !skipped.isEmpty {
      summary += "\n변경되었거나 접근할 수 없어 건너뛴 파일 › " + skipped.joined(separator: ", ")
    }
    return summary
  }

  func tests() throws -> String {
    guard let command = test.first, !command.isEmpty else {
      status = 1
      throw ToolFailure("검사 명령을 지정해 주세요.")
    }
    print("검사 ›", test.joined(separator: " "))
    status = 1
    // macOS FileManager may ignore the launcher's sandbox-specific TMPDIR.
    let scratch =
      ProcessInfo.processInfo.environment["TMPDIR"].map {
        URL(fileURLWithPath: $0, isDirectory: true)
      } ?? fm.temporaryDirectory
    let log = scratch.appendingPathComponent(UUID().uuidString)
    try Data().write(to: log, options: .withoutOverwriting)
    defer { try? fm.removeItem(at: log) }
    let file = try FileHandle(forUpdating: log)
    defer { try? file.close() }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = test
    process.currentDirectoryURL = root
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = file
    process.standardError = file
    let finished = DispatchSemaphore(value: 0)
    process.terminationHandler = { _ in finished.signal() }
    try process.run()
    let timedOut = finished.wait(timeout: .now() + 90) == .timedOut
    if timedOut && process.isRunning {
      process.terminate()
      if finished.wait(timeout: .now() + 2) == .timedOut && process.isRunning {
        kill(process.processIdentifier, SIGKILL)
      }
    }
    process.waitUntilExit()
    let code = timedOut ? 124 : Int(process.terminationStatus)
    status = code
    let size = try file.seekToEnd()
    try file.seek(toOffset: size > 14_000 ? size - 14_000 : 0)
    let raw = try file.read(upToCount: 14_000) ?? Data()
    var output = String(String(decoding: raw, as: UTF8.self).suffix(3500))
    if timedOut { output += "\n검사가 90초를 초과했습니다." }
    print(output)
    return "exit=\(code)\n" + output
  }

  func call(_ name: String, _ args: [String: String]) throws -> String {
    func value(_ key: String) throws -> String {
      guard let value = args[key] else { throw ToolFailure("필수 인자 \(key)가 빠졌습니다.") }
      return value
    }
    print("도구 ›", name, args["path"] ?? "")
    switch name {
    case "list_files": return try scan()
    case "search": return try scan(query: value("query"))
    case "run_tests": return try tests()
    case "read_file", "write_file", "replace_text":
      let path = try value("path")
      let url = try safe(path)
      if name == "read_file" {
        let content = try text(url)
        snapshots[url] = content
        return String(content.prefix(12_000))
          + (content.count > 12_000 ? "\n[나머지 생략. replace_text만 사용하세요.]" : "")
      }
      if name == "write_file" {
        guard (snapshots[url]?.count ?? 0) <= 12_000 else {
          throw ToolFailure("큰 파일은 replace_text로만 수정하세요.")
        }
        return try save(path, url, value("content"))
      }
      let old = try value("old")
      guard var content = snapshots[url], !old.isEmpty,
        let match = content.range(of: old, options: .literal),
        content[match.upperBound...].range(of: old, options: .literal) == nil
      else {
        throw ToolFailure("읽은 파일에서 원문이 정확히 한 번 일치해야 합니다.")
      }
      content.replaceSubrange(match, with: try value("new"))
      return try save(path, url, content)
    default: throw ToolFailure("알 수 없는 도구입니다.")
    }
  }
}
