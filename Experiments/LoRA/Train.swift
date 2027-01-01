import MLX
import MLXOptimizers
import Foundation
import MLXLLM
import MLXLMCommon
import Tokenizers

struct Loader: TokenizerLoader {
  func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
    Bridge(base: try await AutoTokenizer.from(modelFolder: directory))
  }
}

struct Bridge: MLXLMCommon.Tokenizer {
  let base: any Tokenizers.Tokenizer
  var bosToken: String? { base.bosToken }
  var eosToken: String? { base.eosToken }
  var unknownToken: String? { base.unknownToken }
  func encode(text: String, addSpecialTokens: Bool) -> [Int] {
    base.encode(text: text, addSpecialTokens: addSpecialTokens)
  }
  func decode(tokenIds: [Int], skipSpecialTokens: Bool) -> String {
    base.decode(tokens: tokenIds, skipSpecialTokens: skipSpecialTokens)
  }
  func convertTokenToId(_ token: String) -> Int? { base.convertTokenToId(token) }
  func convertIdToToken(_ id: Int) -> String? { base.convertIdToToken(id) }
  func applyChatTemplate(
    messages: [[String: any Sendable]], tools: [[String: any Sendable]]?,
    additionalContext: [String: any Sendable]?
  ) throws -> [Int] {
    try base.applyChatTemplate(
      messages: messages, tools: tools, additionalContext: additionalContext)
  }
}

@main
struct TrainingSmoke {
  static func main() async throws {
    if CommandLine.arguments.count > 1 {
      try await Specialists.run(checkOnly: CommandLine.arguments[1] == "--check-data")
      return
    }
    let folder = URL(fileURLWithPath: "models/Qwen3.5-9B-4bit", isDirectory: true)
    let output = URL(fileURLWithPath: "Experiments/LoRA/.build", isDirectory: true)
    let context = try await LLMModelFactory.shared.load(from: folder, using: Loader())
    let model = context.model
    MLXRandom.seed(42)
    let config = LoRAConfiguration(numLayers: 1, loraParameters: .init(
      rank: 4, scale: 4, keys: ["self_attn.q_proj", "self_attn.v_proj"]))
    let adapter = try LoRAContainer.from(model: model, configuration: config)
    precondition(model.modules().filter { $0 is QLoRALinear }.count == 2)
    let params = model.trainableParameters().flattened()
    precondition(params.count == 4 && params.allSatisfy { $0.0.contains(".lora_") })
    print("trainable", params.reduce(0) { $0 + $1.1.size })
    let train = ["두 수를 더하는 스위프트 함수\nfunc 합(_ a: Int, _ b: Int) -> Int { a + b }"]
    let probe = ["두 수를 곱하는 스위프트 함수\nfunc 곱(_ a: Int, _ b: Int) -> Int { a * b }"]
    func loss(_ data: [String]) -> Float {
      LoRATrain.evaluate(model: model, dataset: data, tokenizer: context.tokenizer,
                         batchSize: 1, batchCount: 1)
    }
    let baseline = loss(train)
    print("before train", baseline, "probe", loss(probe))
    try LoRATrain.train(model: model, train: train, validate: probe,
      optimizer: Adam(learningRate: 0.001, biasCorrection: true), tokenizer: context.tokenizer,
      parameters: .init(batchSize: 1, iterations: 3, stepsPerReport: 1)) {
        print($0)
        return .more
      }
    let trained = loss(train)
    print("after train", trained, "probe", loss(probe))
    try LoRATrain.saveLoRAWeights(model: model, url: output.appendingPathComponent("adapters.safetensors"))
    try JSONEncoder().encode(config).write(to: output.appendingPathComponent("adapter_config.json"))
    adapter.unload(from: model)
    let reverted = loss(train)
    try LoRAContainer.from(directory: output).load(into: model)
    let reloaded = loss(train)
    print("unloaded", reverted, "reloaded", reloaded, "peak MLX bytes", Memory.peakMemory)
    precondition(trained < baseline && abs(reverted - baseline) < 0.001 && abs(reloaded - trained) < 0.001)
  }
}
