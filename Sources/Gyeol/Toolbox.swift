import Foundation
import MLXLMCommon

struct RetryTests: LocalizedError {
  let summary: String
  var errorDescription: String? { "재시도 후에도 검사가 실패했습니다. /되돌리기로 직전 편집을 취소할 수 있습니다." }
}

final class Toolbox: @unchecked Sendable {
  private var failures = 0
  let session: Session
  let readOnly: Bool
  private(set) var specs = [MLXLMCommon.ToolSpec]()
  private var enabled = Set<String>()
  private var steps = 0
  private var last = ""
  private var repeats = 0
  private var remaining = 34000
  private let lock = NSLock()
  init(session: Session, readOnly: Bool, computer: Bool, test: Bool, git: Bool, shell: Bool, inspect: Bool) {
    self.session = session
    self.readOnly = readOnly
    func add(_ name: String, _ description: String, _ fields: [String] = []) {
      enabled.insert(name)
      let props = Dictionary(uniqueKeysWithValues: fields.map { ($0, ["type": "string"]) })
      let params: [String: any Sendable] = [
        "type": "object", "properties": props, "required": fields,
      ]
      let fn: [String: any Sendable] = [
        "name": name, "description": description, "parameters": params,
      ]
      specs.append(["type": "function", "function": fn])
    }
    add("list_files", "프로젝트 파일 목록")
    add("search", "문자열 검색", ["query"])
    add("read_file", "기존 파일 수정 전 필수. 상대 경로", ["path"])
    if git {
      add("git_status", "Git 변경 상태")
      add("git_diff", "Git 수정 내역")
      add("git_log", "최근 커밋")
    }
    if readOnly { return }
    add("write_file", "파일 전체를 쓰거나 새로 생성. 코드 블록 표시 제외", ["path", "content"])
    add("replace_text", "정확히 한 곳의 기존 문자열을 치환", ["path", "old", "new"])
    if test { add("run_tests", "지정한 검사를 실행하고 결과를 읽습니다") }
    add("diagnostics", "Swift, JavaScript, JSON 구문 검사", ["path"])
    if shell { add("run_command", "쉘 명령. 매번 사용자 확인 필요. 검사에는 run_tests 우선", ["command"]) }
    if computer || inspect {
      add("computer_status", "Mac 접근성 및 화면 기록 권한")
      add("computer_inspect", "앞에 있는 창의 요소와 ID 읽기")
      guard computer else { return }
      add("computer_open", "설치된 앱 열기", ["app"])
      add("computer_click", "직전 탐색에서 얻은 ID로 요소 클릭", ["id"])
      add("computer_type", "입력란에 문자열 입력", ["text"])
      add("computer_key", "return tab escape backspace left right up down space", ["key"])
      add("computer_scroll", "위아래 스크롤 -20부터 20", ["amount"])
      add("computer_screenshot", "화면을 임시 PNG로 저장, 모델에 이미지는 전달 안 됨")
    }
  }
  func call(_ name: String, _ args: [String: String]) throws -> String {
    lock.lock()
    defer { lock.unlock() }
    guard enabled.contains(name) else { throw Failure("현재 사용할 수 없는 도구입니다. " + name) }
    steps += 1
    let fingerprint = name + args.keys.sorted().map { $0 + "=" + (args[$0] ?? "") }.joined()
    repeats = fingerprint == last ? repeats + 1 : 1
    last = fingerprint
    guard steps <= (readOnly ? 7 : 16), repeats <= 3, remaining > 0 else {
      throw Failure("반복 또는 문맥 한도에 도달했습니다. 변경 내역을 확인하고 범위를 좁혀 주세요.")
    }
    let result: String
    do {
      if name.hasPrefix("computer_") {
        print("Mac ›", name)
        result = try Computer.call(name, args)
      } else if name.hasPrefix("git_") || name == "run_command" || name == "diagnostics" {
        print("프로젝트 ›", name)
        result = try Commands.call(name, args)
      } else {
        result = try session.call(name, args)
      }
    } catch {
      if error.localizedDescription.contains("거절") { throw error }
      print("도구 오류 ›", error.localizedDescription)
      return "오류 " + error.localizedDescription
    }
    guard !session.denied, !(name == "run_command" && result.contains("거절")) else {
      throw Failure("사용자가 변경 또는 실행을 거절했습니다.")
    }
    if name == "run_tests", let code = session.status, code != 0 {
      failures += 1
      if failures >= 2 { throw RetryTests(summary: String(result.suffix(1200))) }
    }
    let output = String(result.prefix(remaining))
    remaining -= output.count
    return output
  }
}
