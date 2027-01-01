import AppKit

// A self-contained, non-activating app. The only side effect is this test's receipt.
final class Form: NSObject {
  let window = NSWindow(contentRect: NSRect(x: -12000, y: -12000, width: 420, height: 200),
                        styleMask: [.titled], backing: .buffered, defer: false)
  let input = NSTextField(frame: NSRect(x: 20, y: 75, width: 240, height: 30))
  let submit = NSButton(title: "검사 제출", target: nil, action: nil)
  let secure = NSSecureTextField(frame: NSRect(x: 20, y: 120, width: 240, height: 30))
  let feedback = NSTextField(labelWithString: "대기")
  var count = 0

  func show() {
    window.alphaValue = 0
    window.title = "Gyeol AX fixture"
    window.ignoresMouseEvents = true
    window.isExcludedFromWindowsMenu = true
    submit.frame = NSRect(x: 20, y: 30, width: 150, height: 35)
    submit.target = self
    submit.action = #selector(receive)
    feedback.frame = NSRect(x: 190, y: 30, width: 180, height: 35)
    input.stringValue = "CANARY_EDIT"
    input.placeholderString = "연습 입력란"
    secure.placeholderString = "CANARY_PRIVATE"
    secure.stringValue = "CANARY_SECRET"
    for view in [submit, input, secure, feedback] { window.contentView!.addSubview(view) }
    window.orderBack(nil)
  }

  @objc private func receive() {
    count += 1
    feedback.stringValue = "제출 완료 \(count)"
    try? input.stringValue.write(toFile: "receipt-\(count)", atomically: false, encoding: .utf8)
  }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let form = Form()
form.show()
DispatchQueue.main.asyncAfter(deadline: .now() + 30) { exit(0) }
app.run()
