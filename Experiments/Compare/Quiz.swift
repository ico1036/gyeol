import Foundation
import MLX
import MLXLLM
import MLXLMCommon
struct Question: Decodable {
  let question, A, B, C, D: String
  let answer: Int
}
struct Dataset: Decodable {
  struct Record: Decodable { let row: Question }
  let rows: [Record]
}

@main struct Quiz {
  static func main() async throws {
    let input = URL(fileURLWithPath: ".state/kmmlu.json")
    let data = try JSONDecoder().decode(Dataset.self, from: Data(contentsOf: input))
    let keys = ["A","B","C","D"]
    let context = try await LLMModelFactory.shared.load(
      from: URL(fileURLWithPath: CommandLine.arguments[1]), using: Loader())
    if CommandLine.arguments.count > 2 {
      try LoRAContainer.from(directory: URL(fileURLWithPath: CommandLine.arguments[2])).load(into: context.model)
    }
    let tokenizer = context.tokenizer
    let ids = keys.map { key -> Int32 in
      let t = tokenizer.encode(text: key, addSpecialTokens: false)
      precondition(t.count == 1)
      return Int32(t[0])
    }
    var correct = 0
    let n = 40
    precondition(data.rows.count >= n)
    for i in 0..<n {
      let q = data.rows[i].row
      let choices = [q.A,q.B,q.C,q.D]
      // Balance label positions, since the source slice has no correct A.
      let label = (i * 3 + i / 4) % 4
      let options = (0..<4).map { k in
        keys[k] + ". " + choices[(q.answer - 1 - label + k + 4) % 4]
      }
      let prompt = "컴퓨터과학 객관식 문제입니다. 정답에 해당하는 알파벳 하나만 답하세요.\n" + q.question + "\n" + options.joined(separator:"\n") + "\n정답:"
      let tokens = tokenizer.encode(text: prompt, addSpecialTokens:true)
      let input = LMInput.Text(tokens: MLXArray(tokens.map(Int32.init)).reshaped(1,-1))
      let logits = context.model.nextTokenLogits(input, cache: try context.model.newCache(parameters:nil), state:nil).logits
      let prediction = logits[0,-1].take(MLXArray(ids), axis:0).argMax().item(Int.self)
      if prediction == label { correct += 1 }
      print(i,keys[label],keys[prediction])
    }
    print("KMMLU-CS",correct,n)
  }
}
