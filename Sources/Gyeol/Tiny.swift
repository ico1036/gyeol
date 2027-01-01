import Foundation
import MLX

/// Optional eight-block character-to-word model. It never calls tools.
final class Tiny {
  private let chars: [String: Int]
  private let words: [String]
  private let weights: [String: MLXArray]

  private let prefix: String?
  init(directory: URL, prefix: String?) throws {
    self.prefix = prefix
    let data = try Data(contentsOf: directory.appendingPathComponent("vocab.json"))
    guard let vocab = try JSONSerialization.jsonObject(with: data) as? [Any],
      vocab.count == 2, let chars = vocab[0] as? [String: Int],
      let words = vocab[1] as? [String],
      Set(chars.values) == Set(3..<(3 + chars.count))
    else {
      throw Self.invalid("vocab.json")
    }
    self.chars = chars
    self.words = words
    let weights = try loadArrays(url: directory.appendingPathComponent("model.safetensors"))
    var shapes = [
      "token.weight": [chars.count + words.count + 3, 320],
      "position.weight": [64, 320], "norm.weight": [320], "norm.bias": [320],
      "output.weight": [words.count + 1, 320], "output.bias": [words.count + 1],
    ]
    for i in 0..<8 {
      let b = "blocks.\(i)."
      for name in ["query", "key", "value", "out"] {
        shapes[b + "attention.\(name)_proj.weight"] = [320, 320]
      }
      for name in ["ln1", "ln2"] {
        shapes[b + name + ".weight"] = [320]
        shapes[b + name + ".bias"] = [320]
      }
      shapes[b + "linear1.weight"] = [1280, 320]
      shapes[b + "linear1.bias"] = [1280]
      shapes[b + "linear2.weight"] = [320, 1280]
      shapes[b + "linear2.bias"] = [320]
    }
    for (name, shape) in shapes where weights[name]?.shape != shape {
      throw Self.invalid(name)
    }
    self.weights = weights
  }

  private static func invalid(_ name: String) -> NSError {
    NSError(
      domain: "Gyeol.Tiny", code: 1,
      userInfo: [
        NSLocalizedDescriptionKey: "소형 모델의 자료가 올바르지 않습니다. \(name)"
      ])
  }

  private func norm(_ input: MLXArray, _ name: String) -> MLXArray {
    MLXFast.layerNorm(
      input, weight: weights[name + ".weight"], bias: weights[name + ".bias"], eps: 1e-5)
  }

  private func linear(_ input: MLXArray, _ name: String) -> MLXArray {
    let w = weights[name + ".weight"]!.transposed()
    if let bias = weights[name + ".bias"] { return addMM(bias, input, w) }
    return matmul(input, w)
  }

  private func next(_ ids: [Int32]) -> Int {
    let n = ids.count
    let tokens = weights["token.weight"]![MLXArray(ids)]
    var h = tokens + weights["position.weight"]![0..<n] * 0.25
    for i in 0..<8 {
      let b = "blocks.\(i)."
      let x = norm(h, b + "ln1")
      func heads(_ name: String) -> MLXArray {
        linear(x, b + "attention.\(name)_proj").reshaped(1, n, 5, 64).transposed(0, 2, 1, 3)
      }
      let attention = MLXFast.scaledDotProductAttention(
        queries: heads("query"), keys: heads("key"), values: heads("value"),
        scale: 0.125, mask: .causal)
      let merged = attention.transposed(0, 2, 1, 3).reshaped(n, 320)
      h = h + linear(merged, b + "attention.out_proj")
      let y = linear(norm(h, b + "ln2"), b + "linear1")
      let gelu = y * (1 + MLX.erf(y / Float(2).squareRoot())) / 2
      h = h + linear(gelu, b + "linear2")
    }
    let logits = linear(norm(h, "norm"), "output")
    return logits[n - 1].argMax().item(Int.self)
  }

  func answer(_ prompt: String) throws -> String {
    var clean = prompt.precomposedStringWithCanonicalMapping.lowercased()
      .replacingOccurrences(of: "[^가-힣a-z0-9]", with: "", options: .regularExpression)
    if let prefix, clean.hasPrefix(prefix) { clean.removeFirst(prefix.count) }
    var ids = clean.suffix(36).map { Int32(chars[String($0)] ?? 1) }
    ids.append(2)
    var output: [String] = []
    for _ in 0..<20 {
      let index = next(ids)
      if index == 0 { break }
      output.append(words[index - 1])
      ids.append(Int32(index + chars.count + 2))
    }
    return output.joined(separator: " ")
  }
}
