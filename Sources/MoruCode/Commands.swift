import Darwin
import Foundation

enum Commands {
  private static func error(_ message: String) -> NSError {
    NSError(domain: "MoruCode.Commands", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
  }

  static func call(_ name: String, _ args: [String: String]) throws -> String {
    switch name {
    case "git_status":
      return try git(["status", "--short", "--branch", "--ignore-submodules=all"])
    case "git_diff":
      var files = ["."]
      if let path = args["path"], !path.isEmpty {
        _ = try projectFile(path)
        files = [":(literal)" + path]
      }
      // A directory diff must respect the same private-file boundary as a direct read.
      files += [
        "**/.*", "**/.*/**", "**/*.env", "**/id_rsa", "**/id_ed25519",
        "**/*.pem", "**/*.key", "**/*.p12", "**/*.pfx",
      ].map { ":(exclude,icase,glob)" + $0 }
      let diff = [
        "diff", "--no-color", "--no-ext-diff", "--no-textconv", "--ignore-submodules=all",
      ]
      let staged = try git(diff + ["--cached", "--"] + files)
      let working = try git(diff + ["--"] + files)
      return "스테이징된 변경\n\(staged)\n작업 폴더 변경\n\(working)"
    case "git_log":
      return try git(["log", "-5", "--no-show-signature", "--no-color", "--format=%h %as %s"])
    case "diagnostics":
      let url = try projectFile(args["path"] ?? "")
      let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
      guard info.isRegularFile == true, (info.fileSize ?? Int.max) <= 2_000_000 else {
        throw error("2MB 이하의 일반 파일을 지정해 주세요.")
      }
      switch url.pathExtension.lowercased() {
      case "swift":
        return try run("/usr/bin/swiftc", ["-frontend", "-parse", url.path], seconds: 30)
      case "js", "mjs", "cjs":
        return try run("/usr/bin/env", ["node", "--check", url.path], seconds: 15)
      case "json":
        do {
          _ = try JSONSerialization.jsonObject(
            with: Data(contentsOf: url), options: [.fragmentsAllowed])
          return "exit=0\nJSON 구문 검사 통과"
        } catch {
          let detail = (error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String
          return "exit=1\n" + String((detail ?? error.localizedDescription).prefix(1000))
        }
      default: throw error("Swift, JavaScript, JSON 파일의 구문만 검사할 수 있습니다.")
      }
    case "run_command":
      guard let command = args["command"], command.utf8.count <= 4096,
        !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        !command.unicodeScalars.contains(where: {
          $0 != "\n" && $0 != "\t" && CharacterSet.controlCharacters.contains($0)
        })
      else { throw error("유효한 명령을 입력해 주세요.") }
      guard isatty(STDIN_FILENO) != 0, isatty(STDOUT_FILENO) != 0 else {
        throw error("명령 실행은 대화형 터미널에서 직접 승인해야 합니다.")
      }
      print("다음 셸 명령은 프로젝트 파일을 변경할 수 있습니다.")
      print(
        command.split(separator: "\n", omittingEmptySubsequences: false).map { "  │ " + $0 }.joined(
          separator: "\n"))
      print("이번 명령을 실행할까요? [y/N] ", terminator: "")
      fflush(nil)
      let reply = readLine()?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
      guard ["y", "yes", "네", "응"].contains(reply) else {
        return "사용자가 명령 실행을 거절했습니다. 명령을 다시 요청하지 마세요."
      }
      return try run("/bin/zsh", ["-f", "-c", command], seconds: 90)
    default: throw error("지원하지 않는 명령 도구입니다.")
    }
  }

  private static func projectFile(_ path: String) throws -> URL {
    let fm = FileManager.default
    var item = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
    let parts = path.split(separator: "/").filter { $0 != "." }
    guard !parts.isEmpty, !path.hasPrefix("/"), !path.utf8.contains(0) else {
      throw error("프로젝트 상대 경로를 지정해 주세요.")
    }
    for part in parts {
      item.appendPathComponent(String(part))
      let lower = part.lowercased()
      guard !lower.hasPrefix("."), !["id_rsa", "id_ed25519"].contains(lower),
        ![".pem", ".key", ".p12", ".pfx", ".env"].contains(where: lower.hasSuffix),
        (try? fm.destinationOfSymbolicLink(atPath: item.path)) == nil
      else {
        throw error("숨김 파일, 키, 링크 또는 상위 폴더를 지정할 수 없습니다.")
      }
    }
    return item
  }

  private static func git(_ args: [String]) throws -> String {
    try run(
      "/usr/bin/git",
      [
        "--no-pager", "--no-optional-locks",
        "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false",
        "-c", "color.ui=false", "-c", "core.quotePath=false",
        "-c", "log.showSignature=false",
      ] + args, seconds: 15)
  }

  private static func run(_ executable: String, _ args: [String], seconds: Int) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = args
    process.currentDirectoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    var env = ProcessInfo.processInfo.environment
    if executable == "/usr/bin/git" {
      env = env.filter { !$0.key.hasPrefix("GIT_") }
      env["GIT_CONFIG_NOSYSTEM"] = "1"
      env["GIT_CONFIG_GLOBAL"] = "/dev/null"
      env["GIT_TERMINAL_PROMPT"] = "0"
      env["GIT_CEILING_DIRECTORIES"] = process.currentDirectoryURL?.deletingLastPathComponent().path
    }
    process.environment = env
    process.standardInput = FileHandle.nullDevice
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    let reader = pipe.fileHandleForReading
    let fd = reader.fileDescriptor
    guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else { throw error("출력 파이프 설정에 실패했습니다.") }
    try process.run()
    let deadline = DispatchTime.now() + .seconds(seconds)
    var output = Data()
    let limit = 12_000
    var buffer = [UInt8](repeating: 0, count: 8192)
    var timedOut = false
    while true {
      if DispatchTime.now() >= deadline {
        timedOut = true
        if process.isRunning {
          let pid = process.processIdentifier
          kill(getpgid(pid) == pid ? -pid : pid, SIGKILL)
        }
        break
      }
      let count = read(fd, &buffer, buffer.count)
      if count > 0 {
        if output.count <= limit {
          output.append(contentsOf: buffer.prefix(min(count, limit + 1 - output.count)))
        }
      } else if process.isRunning {
        usleep(10_000)
      } else {
        break
      }
    }
    process.waitUntilExit()
    let status = timedOut ? 124 : Int(process.terminationStatus)
    let text = String(decoding: output.prefix(limit), as: UTF8.self)
    let suffix =
      (output.count > limit ? "\n[나머지 출력 생략]" : "")
      + (timedOut ? "\n명령이 \(seconds)초를 초과했습니다." : "")
    return "exit=\(status)\n" + text + suffix
  }
}
