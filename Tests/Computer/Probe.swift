// Concatenated after Computer.swift in a private build folder. Only internal read access is
// needed: the CLI's frontmost-app selector and approval dialog are never used or changed.
private struct ProbeError: Error, CustomStringConvertible {
  let description: String
  init(_ text: String) { description = text }
}
extension Computer {
  static func benchmark() throws {
    guard AXIsProcessTrusted() else { throw ProbeError("No accessibility permission. No requests made.") }
    let fixture = Process()
    fixture.executableURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
      .appendingPathComponent("fixture")
    try fixture.run()
    defer {
      if fixture.isRunning { fixture.terminate() }
      fixture.waitUntilExit()
    }
    let pid = fixture.processIdentifier
    func inspectFixture() throws -> String {
      guard fixture.isRunning else { throw ProbeError("Fixture stopped") }
      let result = try inspect(pid, app: "Gyeol QA")
      guard !result.contains("CANARY"), !result.contains("연습용-") else {
        throw ProbeError("Input leaked into accessibility summary")
      }
      return result
    }
    func element(_ role: String, in text: String) throws -> AXUIElement {
      guard let row = text.split(separator:"\n").first(where: { $0.contains("] " + role + " ") }),
            let end = row.firstIndex(of: "]"), row.first == "[",
            let item = items[String(row[row.index(after:row.startIndex)..<end])],
            item.pid == pid, fixture.isRunning else { throw ProbeError("Missing fixture \(role)") }
      var owner: pid_t = 0
      guard AXUIElementGetPid(item.element, &owner) == .success, owner == pid else {
        throw ProbeError("Refused unrelated target")
      }
      return item.element
    }
    var tree = ""
    for _ in 0..<80 {
      Thread.sleep(forTimeInterval:0.05)
      tree = try inspectFixture()
      if tree.contains("AXButton 검사 제출") && tree.contains("AXTextField") { break }
    }
    guard tree.contains("Gyeol AX fixture"), tree.components(separatedBy:"AXTextField").count == 2 else {
      throw ProbeError("Expected one regular text field and no secure field")
    }
    print("PASS fixture inspection and redaction")
    for round in 1...3 {
      let started = ProcessInfo.processInfo.systemUptime
      let text = "연습용-\(round)-\(UUID().uuidString.prefix(6))"
      let input = try element("AXTextField", in:tree)
      let button = try element("AXButton", in:tree)
      guard AXUIElementSetAttributeValue(input, kAXValueAttribute as CFString, text as CFString) == .success else {
        throw ProbeError("Cannot set fixture text")
      }
      guard AXUIElementPerformAction(button,kAXPressAction as CFString) == .success else {
        throw ProbeError("Cannot press fixture button")
      }
      let receipt = "receipt-\(round)"
      for _ in 0..<60 {
        Thread.sleep(forTimeInterval:0.025)
        if FileManager.default.fileExists(atPath:receipt) { break }
      }
      guard try String(contentsOfFile:receipt,encoding:.utf8) == text else {
        throw ProbeError("Fixture received different input")
      }
      tree = try inspectFixture()
      guard tree.contains("제출 완료 \(round)") else { throw ProbeError("No status update") }
      print("PASS round \(round) · AXValue → AXPress → receipt → inspect · \(Int((ProcessInfo.processInfo.systemUptime-started)*1000)) ms")
    }
  }
}
do { try Computer.benchmark() } catch { print("FAIL",error); exit(1) }
