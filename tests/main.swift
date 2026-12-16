import Foundation

let fm = FileManager.default
let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? fm.removeItem(at: root) }
let files = [
  ".codex/sessions/2026/12/16/session.jsonl", ".claude/projects/example/uuid.jsonl",
  ".codex/sessions/2026/12/16/batch.jsonl",
].map { root.appendingPathComponent($0) }
for f in files {
  try fm.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
}
let iso = ISO8601DateFormatter()
iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
func line(_ o: Object) -> Data {
  var v = o
  v["timestamp"] = iso.string(from: Date())
  return try! JSONSerialization.data(withJSONObject: v) + Data([10])
}
func record(_ i: Int, _ d: Data) {
  let f = try! FileHandle(forWritingTo: files[i])
  f.seekToEndOfFile()
  f.write(d)
  f.closeFile()
}
func codex(_ id: String) -> Data {
  line([
    "type": "event_msg",
    "payload": ["type": "task_complete", "turn_id": id, "last_agent_message": "Fatto"],
  ])
}
try
  (line(["type": "session_meta", "payload": ["source": "vscode", "thread_source": "user"]])
  + codex("old")).write(to: files[0])
let w = Sessions(home: root)
precondition(w.poll().isEmpty)
Thread.sleep(forTimeInterval: 0.05)
let message = codex("a")
record(0, message.prefix(50))
precondition(w.poll().isEmpty)
record(0, message.dropFirst(50))
record(0, message)
let a = w.poll()
precondition(a.count == 1 && a.first?.source == "Codex")
try (line(["payload": ["source": "exec"]]) + codex("batch")).write(to: files[2])
func claude(_ id: String, _ end: String) -> Data {
  line([
    "type": "assistant",
    "message": [
      "id": id, "role": "assistant", "stop_reason": end,
      "content": [
        ["type": "thinking", "thinking": "Omesso"], ["type": "text", "text": "Risposta"],
      ],
    ],
  ])
}
try (claude("b", "tool_use") + claude("c", "end_turn")).write(to: files[1])
let b = w.poll(force: true)
precondition(b.count == 1 && b.first?.source == "Claude" && b.first?.text == "Risposta")
precondition(w.poll().isEmpty)
let clean = spoken(
  "Ciao **Alex**. [Link](https://example.org)\n```swift\nprint(1)\n```\npassword: esempio")
precondition(
  !clean.contains("print") && !clean.contains("example") && !clean.contains("esempio")
    && clean.contains("Alex"))
precondition(segments(String(repeating: "ciao ", count: 200)).allSatisfy { $0.count <= 220 })
print("Sessions, partial lines, deduplication, new sessions, exclusions, speech cleanup OK")
let approval = reply(
  ["type": "event_msg", "payload": ["type": "exec_approval_request", "call_id": "approval"]],
  codex: true)
precondition(approval?.kind == "permission" && approval?.notice != a.first?.notice)
let isolated = Sessions(home: root)
_ = isolated.poll(claudeEnabled: false)
record(1, claude("hidden", "end_turn"))
record(0, codex("visible"))
precondition(isolated.poll(claudeEnabled: false).map { $0.id } == ["visible"])
