import Foundation
import FoundationModels
import MLXLLM
import MLXLMCommon
import Tokenizers

struct Failure: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

struct Loader: TokenizerLoader {
  func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
    Bridge(base: try await AutoTokenizer.from(modelFolder: directory))
  }
}

private struct Bridge: MLXLMCommon.Tokenizer {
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

enum Engine {
  case mlx(ModelContainer, Int?)
  case tiny(Tiny)
  case apple
  static func models(_ root: URL) -> [String] {
    let fm = FileManager.default
    let dirs =
      (try? fm.contentsOfDirectory(
        at: root.appendingPathComponent("models"), includingPropertiesForKeys: nil)) ?? []
    var result = dirs.filter { dir in
      fm.fileExists(atPath: dir.appendingPathComponent("config.json").path)
        && (try? fm.contentsOfDirectory(atPath: dir.path).contains { $0.hasSuffix(".safetensors") })
          == true
    }.map(\.lastPathComponent).sorted()
    if Experts.ready(root) { result.append(Experts.name) }
    if #available(macOS 26, *), SystemLanguageModel.default.isAvailable { result.append("apple") }
    return result
  }
  static func load(_ name: String, root: URL, adapter: String?, window: Int?) async throws -> Engine {
    if window != nil && ![Experts.base, "Qwen3.5-9B-4bit"].contains(name) {
      throw Failure("--window는 Qwen3.5 4B와 9B에만 적용합니다.")
    }
    if name == "apple" {
      guard adapter == nil else { throw Failure("Apple 모델은 MLX 어댑터를 지원하지 않습니다.") }
      guard #available(macOS 26, *), SystemLanguageModel.default.isAvailable else {
        throw Failure("Apple 내장 모델을 사용할 수 없습니다.")
      }
      return .apple
    }
    let dir =
      name.contains("/")
      ? URL(fileURLWithPath: name)
      : root.appendingPathComponent("models").appendingPathComponent(name)
    guard FileManager.default.fileExists(atPath: dir.appendingPathComponent("config.json").path)
    else { throw Failure("로컬 모델을 찾지 못했습니다. --models로 확인하세요.") }
    let config = try Data(contentsOf: dir.appendingPathComponent("config.json"))
    if let metadata = try JSONSerialization.jsonObject(with: config) as? [String: Any],
      metadata["model_type"] as? String == "char_word_transformer_v1"
    {
      guard adapter == nil else { throw Failure("소형 모델은 MLX 어댑터를 지원하지 않습니다.") }
      return .tiny(try Tiny(directory: dir, prefix: metadata["ignore_prefix"] as? String))
    }
    let container = try await LLMModelFactory.shared.loadContainer(from: dir, using: Loader())
    if let adapter {
      let url = URL(fileURLWithPath: adapter, isDirectory: true)
      try await container.perform { context in
        try LoRAContainer.from(directory: url).load(into: context.model)
      }
      print("어댑터 적용 완료")
    }
    return .mlx(container, window)
  }

  func answer(_ prompt: String, instruction: String, tools: Toolbox) async throws -> String {
    switch self {
    case .tiny(let tiny):
      let text = try tiny.answer(prompt)
      print(text)
      return text
    case .apple:
      if #available(macOS 26, *) {
        let chat = LanguageModelSession(instructions: instruction)
        let response = try await chat.respond(to: prompt)
        print(response.content)
        return response.content
      }
      throw Failure("Apple 모델은 macOS 26 이상에서 지원합니다.")
    case .mlx(let model, let window):
      var config = GenerateParameters()
      config.maxTokens = tools.readOnly ? 900 : 3072
      config.temperature = 0
      config.maxKVSize = window
      let chat = MLXLMCommon.ChatSession(
        model, instructions: instruction, generateParameters: config,
        additionalContext: ["enable_thinking": false], tools: tools.specs,
        toolDispatch: { call in
          let args = call.function.arguments.mapValues { value -> String in
            if case .string(let s) = value { return s }
            return String(decoding: (try? JSONEncoder().encode(value)) ?? Data(), as: UTF8.self)
          }
          return try tools.call(call.function.name, args)
        })
      var answer = ""
      for try await part in chat.streamResponse(to: prompt) {
        answer += part
        print(part, terminator: "")
        fflush(stdout)
      }
      print()
      if answer.isEmpty { throw Failure("모델이 답변을 생성하지 못했습니다.") }
      return answer
    }
  }
}
