import Darwin
import Foundation
import MachO

enum Launcher {
  private static let profile = #"""
    (version 1)
    (allow default)
    (deny network*)
    (deny file-write*)
    (allow file-write*
        (subpath (param "PROJECT"))
        (subpath (param "SCRATCH"))
        (literal "/dev/null")
        (literal "/dev/tty")
        (regex #"^/dev/ttys[0-9]+$"))
    (deny file-write* (subpath (param "GIT")))
    """#

  private static func error(_ message: String) -> NSError {
    NSError(domain: "MoruCode.Launcher", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
  }

  static func enter() throws -> URL {
    var size: UInt32 = 0
    _ = _NSGetExecutablePath(nil, &size)
    var path = [CChar](repeating: 0, count: Int(size))
    guard _NSGetExecutablePath(&path, &size) == 0 else {
      throw error("모루 코드의 실행 경로를 찾을 수 없습니다.")
    }
    let executable = URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath()
    let root = executable.deletingLastPathComponent().deletingLastPathComponent()
    let fm = FileManager.default
    // Keep the physical /private/tmp prefix for sandbox subpath matching.
    guard let resolved = realpath(fm.currentDirectoryPath, nil) else {
      throw error("현재 프로젝트 폴더를 찾을 수 없습니다.")
    }
    defer { free(resolved) }
    let project = URL(fileURLWithPath: String(cString: resolved), isDirectory: true)
    let comparable = project.resolvingSymlinksInPath()
    let home = fm.homeDirectoryForCurrentUser.resolvingSymlinksInPath()
    let infoOnly =
      CommandLine.arguments.count == 2
      && ["--help", "-h", "--models", "--computer-status"].contains(CommandLine.arguments[1])
    if !infoOnly
      && (comparable.path == "/" || comparable.path == home.path || comparable.path == root.path
        || root.path.hasPrefix(comparable.path + "/"))
    {
      throw error("수정할 프로젝트 폴더에서 실행해 주세요. 설치 폴더와 그 상위 폴더는 제외합니다.")
    }
    if let marker = ProcessInfo.processInfo.environment["MORU_SANDBOX_MARKER"] {
      // The marker only selects the child branch. Require both restrictions to be in force.
      unsetenv("MORU_SANDBOX_MARKER")
      guard deniedWrite(marker), deniedNetwork() else {
        throw error("네트워크 또는 파일 쓰기 제한을 확인할 수 없어 실행을 중단했습니다.")
      }
      return root
    }
    exit(try runIsolated(executable: executable, project: infoOnly ? nil : project))
  }

  private static func deniedWrite(_ marker: String) -> Bool {
    let fd = open(marker, O_WRONLY | O_NONBLOCK | O_NOFOLLOW)
    if fd >= 0 {
      close(fd)
      return false
    }
    return errno == EPERM
  }

  private static func deniedNetwork() -> Bool {
    // A kernel-assigned loopback port tests the policy without contacting any service.
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    guard fd >= 0 else { return errno == EPERM }
    defer { close(fd) }
    var local = sockaddr_in()
    local.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    local.sin_family = sa_family_t(AF_INET)
    local.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)
    return withUnsafePointer(to: &local) { ptr in
      ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == -1 && errno == EPERM
      }
    }
  }

  private static func runIsolated(executable: URL, project: URL?) throws -> Int32 {
    let fm = FileManager.default
    let dir = URL(fileURLWithPath: "/private/tmp/moru-code-\(UUID().uuidString)", isDirectory: true)
    try fm.createDirectory(
      at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: dir) }
    let scratch = dir.appendingPathComponent("work", isDirectory: true)
    try fm.createDirectory(at: scratch, withIntermediateDirectories: false)
    let marker = dir.appendingPathComponent("marker")
    try Data().write(to: marker, options: .withoutOverwriting)
    var env = ProcessInfo.processInfo.environment.filter {
      ["PATH", "TERM", "LANG", "LC_ALL", "USER"].contains($0.key)
    }
    env["HOME"] = scratch.path
    env["CFFIXED_USER_HOME"] = scratch.path
    env["TMPDIR"] = scratch.path
    env["MORU_SANDBOX_MARKER"] = marker.path
    env["HF_HUB_OFFLINE"] = "1"
    env["HF_HUB_DISABLE_TELEMETRY"] = "1"
    let writable = project ?? scratch
    let args =
      [
        "/usr/bin/sandbox-exec",
        "-D", "PROJECT=\(writable.path)", "-D", "GIT=\(writable.path)/.git",
        "-D", "SCRATCH=\(scratch.path)", "-p", profile, executable.path,
      ] + CommandLine.arguments.dropFirst()
    // Keep the worker in the terminal's foreground process group for readLine().
    // Foundation.Process creates another group, causing SIGTTIN on interactive input.
    var argv = args.map { strdup($0) } + [nil]
    var envp = env.map { strdup("\($0.key)=\($0.value)") } + [nil]
    defer {
      for p in argv { free(p) }
      for p in envp { free(p) }
    }
    guard !argv.dropLast().contains(nil), !envp.dropLast().contains(nil) else {
      throw POSIXError(.ENOMEM)
    }
    var pid = pid_t()
    let code = posix_spawn(&pid, args[0], nil, nil, &argv, &envp)
    guard code == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(code)) }
    let previous = signal(SIGINT, SIG_IGN)
    defer { signal(SIGINT, previous) }
    var status: Int32 = 0
    while waitpid(pid, &status, 0) == -1 {
      if errno != EINTR { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
    }
    let terminationSignal = status & 0x7f
    return terminationSignal == 0 ? (status >> 8) & 0xff : 128 + terminationSignal
  }
}
