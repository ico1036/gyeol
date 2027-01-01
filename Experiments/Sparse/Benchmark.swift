
// Appended to Tiny.swift in a temporary build to reuse its validated, private weights.
enum Mode: String, CaseIterable {
  case full, window8, top2, learned
}

func clean(_ s: String) -> String {
  var text = s.precomposedStringWithCanonicalMapping.lowercased()
    .replacingOccurrences(of: "[^가-힣a-z0-9]", with: "", options: .regularExpression)
  if text.hasPrefix("모루야") { text.removeFirst(3) }
  return String(text.suffix(36))
}

final class Router {
  var x = Array(repeating: [MLXArray](), count: 8)
  var y = Array(repeating: [MLXArray](), count: 8)
  var matrices = [MLXArray]()
  func observe(_ layer: Int, _ z: MLXArray, _ act: MLXArray) {
    let energy = log((act * act).reshaped(4,320).sum(axis: 1) + 1e-6)
    let target = (energy - energy.mean()).reshaped(1,4)
    eval(z, target)
    x[layer].append(z)
    y[layer].append(target)
  }
  func fit() {
    for layer in 0..<8 {
      let a = concatenated(x[layer], axis: 0)
      let b = concatenated(y[layer], axis: 0)
      let lr = Float(0.01) / Float(a.shape[0])
      var w = MLXArray.zeros([320,4])
      for _ in 0..<60 {
        w = w - lr * matmul(a.transposed(), matmul(a,w) - b)
        eval(w)
      }
      let residual = matmul(a,w) - b
      let mse = (residual * residual).mean().item(Float.self)
      precondition(mse.isFinite && mse < (b * b).mean().item(Float.self))
      matrices.append(w)
    }
    print("calibration_tokens\t\(x[0].count)")
    x.removeAll()
    y.removeAll()
  }
}
let router = Router()

extension Tiny {
  func encode(_ s: String) -> [Int32] {
    clean(s).map { Int32(chars[String($0)] ?? 1) } + [2]
  }

  // Same incremental KV decoder in all arms; crop before the attention kernel.
  func run(_ ids: [Int32], mode: Mode, generate: Bool, calibrate: Bool = false) -> String {
    var cache = [String: MLXArray]()
    var inputs = ids
    var output = [String]()
    var pos = 0
    while pos < inputs.count {
      var h = weights["token.weight"]![Int(inputs[pos])].reshaped(1,320)
        + weights["position.weight"]![pos] * 0.25
      for i in 0..<8 {
        let b = "blocks.\(i)."
        let x = norm(h, b + "ln1")
        func heads(_ name: String) -> MLXArray {
          let key = b + "attention.\(name)_proj"
          var v = linear(x, key).reshaped(1,5,1,64)
          if name != "query" {
            if let prev = cache[key] {
              let history = mode == .window8 && pos >= 8 ? prev[0...,0...,1...,0...] : prev
              v = concatenated([history, v], axis: 2)
            }
            cache[key] = v
          }
          return v
        }
        let a = MLXFast.scaledDotProductAttention(
          queries: heads("query"), keys: heads("key"), values: heads("value"), scale: 0.125, mask: .none)
        h = h + linear(a.reshaped(1,320), b + "attention.out_proj")
        let z = norm(h, b + "ln2")
        func gelu(_ y: MLXArray) -> MLXArray { y * (1 + MLX.erf(y / Float(2).squareRoot())) / 2 }
        if mode == .learned {
          let selected = argSort(matmul(z, router.matrices[i]).reshaped(4))[2...]
          let w1 = weights[b + "linear1.weight"]!.reshaped(4,320,320).transposed(0,2,1)
          let bias = weights[b + "linear1.bias"]!.reshaped(4,1,320).take(selected, axis: 0)
          let act = gelu(gatherMM(z, w1, lhsIndices: MLXArray.zeros([2], dtype: .uint32),
            rhsIndices: selected) + bias)
          let w2 = weights[b + "linear2.weight"]!.transposed().reshaped(4,320,320)
          let parts = gatherMM(act, w2, rhsIndices: selected)
          h = h + (parts.sum(axis: 0) + weights[b + "linear2.bias"]!)
        } else if mode == .top2 {
          // Four contiguous 320-neuron blocks; route by actual post-GELU energy.
          // The first projection stays dense. Only the second uses two blocks.
          let act = gelu(linear(z, b + "linear1")).reshaped(4,1,320)
          let selected = argSort((act * act).sum(axis: 2).reshaped(4))[2...]
          let w = weights[b + "linear2.weight"]!.transposed().reshaped(4,320,320)
          let parts = gatherMM(act, w, lhsIndices: selected, rhsIndices: selected)
          h = h + (parts.sum(axis: 0) + weights[b + "linear2.bias"]!)
        } else {
          let act = gelu(linear(z, b + "linear1"))
          if calibrate { router.observe(i,z,act) }
          h = h + linear(act, b + "linear2")
        }
      }
      let index = linear(norm(h,"norm"), "output").argMax().item(Int.self)
      pos += 1
      if generate && pos == inputs.count {
        if index == 0 { break }
        output.append(words[index - 1])
        if output.count == 20 { break }
        inputs.append(Int32(index + chars.count + 2))
      }
    }
    return output.joined(separator: " ")
  }
}

let tiny = try Tiny(directory: URL(fileURLWithPath: "models/Umbrella-KO-10M"), prefix: "모루야")
let prompts = [
  ("내 노란 우산 어디 갔지?", "노란 우산"), ("혹시 곰 인형 보셨어요?", "곰 인형"),
  ("내 빨간 장갑 봤니?", "빨간 장갑"), ("내가 둔 투명 우산을 혹시 보셨나요?", "투명 우산"),
  ("검은 우산을 어제 여기 두고 간 것 같은데 못 봤니?", "검은 우산"),
  ("부러진 우산을 찾으러 왔는데 혹시 아직도 여기 있어?", "부러진 우산"),
  ("제 열쇠가 들어왔을까요?", "열쇠"), ("내가 여기 두고 간 공책은 지금 어디에 있어?", "공책"),
  ("왼쪽 이어폰 어디 뒀어?", "이어폰"), ("안경을 두고 갔는데 혹시 찾았어?", "안경"),
  ("파란 장화 어디 갔니?", "파란 장화"), ("목도리를 어제부터 찾고 있는데 어디에 뒀어?", "목도리"),
  ("모루야 너는 누구니?", "모루"), ("너는 뭘 먹고 살아?", "전기"),
  ("오늘은 너무 외로워요", "자리"), ("내일이 너무 걱정돼요", "내일"),
]
for file in ["voice.tsv", "objects.tsv", "feelings.tsv"] where FileManager.default.fileExists(atPath: file) {
  let lines = try String(contentsOfFile: file, encoding: .utf8).split(separator: "\n")
  let training = Set(lines.map { clean(String($0.split(separator: "\t")[0])) })
  for (q, _) in prompts { precondition(!training.contains(clean(q)), q) }
}
let calibration = try String(contentsOfFile: "Experiments/Sparse/calibration.txt", encoding: .utf8)
  .split(separator: "\n").map(String.init)
precondition(Set(calibration.map(clean)).isDisjoint(with: prompts.map { clean($0.0) }))
for q in calibration { _ = tiny.run(tiny.encode(q), mode: .full, generate: false, calibrate: true) }
router.fit()
let modes = Mode.allCases
var hits = [Mode: Int]()
print("질문\t기대 표현\tfull\twindow8\ttop2\tlearned")
for (q, key) in prompts {
  let answers = modes.map { mode in
    let answer = tiny.run(tiny.encode(q), mode: mode, generate: true)
    if answer.contains(key) { hits[mode, default:0] += 1 }
    return answer
  }
  let original = try tiny.answer(q)
  precondition(original == answers[0], q)
  print(([q,key] + answers).joined(separator: "\t"))
}
// Fixed 32 steps regardless of generated length. Synchronize every step via item().
let replay = Array((tiny.encode(prompts[5].0) + tiny.encode(prompts[4].0)).prefix(32))
precondition(replay.count == 32)
var times = [Mode: [Double]]()
for round in 0..<10 {
  for j in 0..<modes.count {
    let mode = modes[(j + round) % modes.count]
    let t = DispatchTime.now().uptimeNanoseconds
    _ = tiny.run(replay, mode: mode, generate: false)
    let ms = Double(DispatchTime.now().uptimeNanoseconds - t)/1e6
    if round > 0 { times[mode,default:[]].append(ms) }
  }
}
print("mode\tkeyword_hits\tmedian_ms_32steps\tsamples_ms")
for mode in modes {
  let samples = times[mode]!
  print([mode.rawValue, "\(hits[mode,default:0])/\(prompts.count)", String(format:"%.2f",samples.sorted()[4]),
    samples.map{ String(format:"%.2f",$0) }.joined(separator:",")].joined(separator:"\t"))
}
