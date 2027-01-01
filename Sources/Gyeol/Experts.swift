import Foundation

/// Top-1 task routing for two LoRA adapters. Permissions are enforced separately by Toolbox.
struct Experts {
  static let name = "gyeol-4b"
  static let base = "Qwen3.5-4B-4bit"
  static let code = "gyeol-ko-4b", mac = "gyeol-mac-4b"
  struct Example: Decodable {
    let domain: String
    let prompt: String
  }
  let weights: [String: Double]

  static func path(_ root: URL, _ expert: String) -> URL {
    root.appendingPathComponent("Experiments/LoRA/.build/" + expert)
  }
  static func ready(_ root: URL) -> Bool {
    let fm = FileManager.default
    return fm.fileExists(atPath: root.appendingPathComponent("models/" + base + "/model.safetensors").path)
      && fm.fileExists(atPath: root.appendingPathComponent("Experiments/LoRA/train.jsonl").path)
      && fm.fileExists(atPath: root.appendingPathComponent("Experiments/LoRA/routing.jsonl").path)
      && [code, mac].allSatisfy { expert in
        ["adapter_config.json", "adapters.safetensors"].allSatisfy {
          fm.fileExists(atPath: path(root, expert).appendingPathComponent($0).path)
        }
      }
  }
  static func features(_ text: String) -> Set<String> {
    let words = text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber })
    var result = Set<String>()
    for word in words {
      let chars = Array(word)
      for (a,b) in zip(chars,chars.dropFirst()) { result.insert(String([a,b])) }
      if chars.count >= 2 { result.insert("^" + word.prefix(2)) }
      if chars.count == 1 { result.insert(String(word)) }
    }
    return result
  }
  init(root: URL) throws {
    let data = try ["train", "routing"].map {
      try String(contentsOf: root.appendingPathComponent("Experiments/LoRA/" + $0 + ".jsonl"), encoding: .utf8)
    }.joined(separator: "\n")
    var counts = [String: Int]()
    for line in data.split(separator: "\n") {
      let example = try JSONDecoder().decode(Example.self, from: Data(line.utf8))
      for key in Self.features(example.prompt) {
        counts[key,default:0] += example.domain == "mac" ? 1 : -1
      }
    }
    weights = counts.mapValues { tanh(Double($0)) }
  }
  func select(_ text: String, macAllowed: Bool) -> String {
    let score = Self.features(text).sorted().reduce(0.0) { $0 + (weights[$1] ?? 0) }
    return macAllowed && score > 1e-8 ? Self.mac : Self.code
  }
}
