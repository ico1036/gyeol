import Foundation

@main struct CheckRouter {
  static func main() throws {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let router = try Experts(root: root)
    for name in ["Experiments/LoRA/heldout.jsonl","Experiments/Compare/router-test.jsonl"] {
      let lines = try String(contentsOfFile:name, encoding:.utf8).split(separator:"\n")
      var hits = 0
      for line in lines {
        let item = try JSONDecoder().decode(Experts.Example.self,from:Data(line.utf8))
        precondition(router.select(item.prompt,macAllowed:false) == Experts.code)
        let expected = item.domain == "code" ? Experts.code : Experts.mac
        let predicted = router.select(item.prompt,macAllowed:true)
        if expected == predicted { hits += 1 } else { print(item.domain,item.prompt) }
      }
      print(name,hits,lines.count)
    }
  }
}
