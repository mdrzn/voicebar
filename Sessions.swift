import Foundation

typealias Object = [String: Any]

func spoken(_ raw: String) -> String {
  var s = raw
  let rules = [
    (#"(?s)(?:```|~~~).*?(?:```|~~~|$)"#, " "),
    (#"(?m)^\s*(?:\$ |>>> |\|?\s*[-:]+\s*\|).*?$"#, " "),
    (#"!?\[([^\]]+)\]\([^)]+\)"#, "$1"),
    (#"(?i)\b(?:https?|file)://\S+|(?:~?/)(?:[\w.-]+/)+\S+"#, " "),
    (#"(?i)\b(?:sk-|ghp_|github_pat_|hf_|xox[bp]-)[\w-]{8,}|\b[a-z\d_-]{32,}\b"#, " "),
    (#"(?im)^.*(?:password|passphrase|api[_ -]?key|access[_ -]?token|secret)\s*[:=].*$"#, " "),
    (#"(?m)^\s{0,3}(?:#{1,6}|[-+*>])\s+"#, ""),
    (#"[*_`#|]+"#, " "),
    (#"\n+"#, ". "),
    (#"\s+"#, " "),
    (#"([.?!:])\s*\."#, "$1"),
  ]
  for (regex, replacement) in rules {
    s = s.replacingOccurrences(of: regex, with: replacement, options: .regularExpression)
  }
  return s.trimmingCharacters(in: .whitespacesAndNewlines)
}

func segments(_ text: String) -> [String] {
  var result = [String]()
  var part = ""
  for word in text.split(separator: " ") {
    if part.count + word.count > 220 && !part.isEmpty {
      result.append(part)
      part = ""
    }
    if word.count > 220 { continue }
    if !part.isEmpty { part += " " }
    part += word
    if part.count >= 100 && ".?!".contains(part.last ?? " ") {
      result.append(part)
      part = ""
    }
  }
  if !part.isEmpty { result.append(part) }
  return result
}

// Only consume completed conversational turns. Ignore tool calls, partial messages and sidechains.
func reply(_ o: Object, codex: Bool) -> Reply? {
  if codex {
    if o["type"] as? String == "event_msg", let p = o["payload"] as? Object,
      let type = p["type"] as? String,
      let kind = [
        "request_user_input": "input", "exec_approval_request": "permission",
        "apply_patch_approval_request": "permission", "error": "error",
      ][type],
      p["will_retry"] as? Bool != true, let id = p["call_id"] as? String ?? p["turn_id"] as? String
    {
      return Reply(source: "Codex", text: "", id: kind + id, kind: kind)
    }
    guard o["type"] as? String == "event_msg", let p = o["payload"] as? Object,
      p["type"] as? String == "task_complete", let text = p["last_agent_message"] as? String,
      let id = p["turn_id"] as? String, (p["root_turn_id"] as? String ?? id) == id
    else { return nil }
    return Reply(source: "Codex", text: text, id: id)
  }
  if o["type"] as? String == "assistant", o["isSidechain"] as? Bool != true,
    let m = o["message"] as? Object, let id = o["uuid"] as? String
  {
    if o["isApiErrorMessage"] as? Bool == true {
      return Reply(source: "Claude", text: "", id: id, kind: "error")
    }
    if let b = m["content"] as? [Object],
      b.contains(where: { $0["name"] as? String == "AskUserQuestion" })
    {
      return Reply(source: "Claude", text: "", id: id, kind: "input")
    }
  }
  guard o["type"] as? String == "assistant", o["isSidechain"] as? Bool != true,
    o["isMeta"] as? Bool != true, let p = o["message"] as? Object,
    p["role"] as? String == "assistant",
    ["end_turn", "stop_sequence"].contains(p["stop_reason"] as? String ?? ""),
    let blocks = p["content"] as? [Object], let id = p["id"] as? String ?? o["uuid"] as? String
  else { return nil }
  let text = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
    .joined(separator: " ")
  return text.isEmpty ? nil : Reply(source: "Claude", text: text, id: id)
}

final class Sessions {
  let home: URL
  private struct Cursor {
    var inode: UInt64
    var offset: UInt64
    var allowed: Bool?
    var rest = Data()
    var skipping = false
  }
  private var positions = [URL: Cursor]()
  private var seen = [String]()
  private let started = Date()
  private var initial = true
  private var files = [(URL, Bool)]()
  private var discovery = Date.distantPast
  private let iso: ISO8601DateFormatter = {
    let d = ISO8601DateFormatter()
    d.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return d
  }()
  init(home: URL = FileManager.default.homeDirectoryForCurrentUser) { self.home = home }

  func poll(force: Bool = false, codexEnabled: Bool = true, claudeEnabled: Bool = true) -> [Reply] {
    let fm = FileManager.default
    if force || Date().timeIntervalSince(discovery) >= 6 {
      discovery = Date()
      files = []
      for (path, depth) in [(".codex/sessions", 4), (".claude/projects", 2)] {
        guard depth == 4 ? codexEnabled : claudeEnabled else { continue }
        let root = home.appendingPathComponent(path).resolvingSymlinksInPath()
        guard
          let it = fm.enumerator(
            at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        else { continue }
        for case let url as URL in it {
          let level = it.level
          if level == depth { it.skipDescendants() }
          if level == depth && url.pathExtension == "jsonl"
            && !url.lastPathComponent.hasPrefix("agent-")
          {
            files.append((url, depth == 4))
          }
        }
      }
    }
    defer { initial = false }
    var result = [Reply]()
    for (url, codex) in files {
      guard let a = try? fm.attributesOfItem(atPath: url.path),
        a[.type] as? FileAttributeType == .typeRegular,
        let size = a[.size] as? UInt64, let inode = a[.systemFileNumber] as? UInt64
      else { continue }
      var c =
        positions[url]
        ?? Cursor(inode: inode, offset: initial ? size : 0, allowed: codex ? nil : true)
      if c.inode != inode || size < c.offset {
        c = Cursor(inode: inode, offset: 0, allowed: codex ? nil : true)
      }
      defer { positions[url] = c }
      guard size > c.offset, c.allowed != false, let file = try? FileHandle(forReadingFrom: url)
      else { continue }
      defer { try? file.close() }
      if c.allowed == nil {
        guard let raw = try? file.read(upToCount: 2_097_152), let end = raw.firstIndex(of: 10),
          let meta = try? JSONSerialization.jsonObject(with: raw.prefix(upTo: end)) as? Object,
          let p = meta["payload"] as? Object
        else { continue }
        c.allowed =
          ["cli", "vscode"].contains(p["source"] as? String ?? "")
          && (p["thread_source"] as? String ?? "user") == "user"
        if c.allowed == false { continue }
      }
      do {
        try file.seek(toOffset: c.offset)
        guard let next = try file.read(upToCount: Int(min(size - c.offset, 4_194_304))) else {
          continue
        }
        c.offset += UInt64(next.count)
        c.rest.append(next)
        var start = c.rest.startIndex
        while let end = c.rest[start...].firstIndex(of: 10) {
          let line = c.rest[start..<end]
          start = end + 1
          if c.skipping {
            c.skipping = false
            continue
          }
          guard line.count < 2_097_152,
            let o = try? JSONSerialization.jsonObject(with: line) as? Object
          else { continue }
          guard var r = reply(o, codex: codex), !seen.contains(r.id),
            let timestamp = o["timestamp"] as? String,
            let time = iso.date(from: timestamp) ?? ISO8601DateFormatter().date(from: timestamp),
            time >= started, Date().timeIntervalSince(time) < 120
          else { continue }
          seen.append(r.id)
          if seen.count > 500 { seen.removeFirst() }
          r.text = spoken(r.text)
          result.append(r)
        }
        c.rest = Data(c.rest[start...])
        if c.rest.count > 2_097_152 {
          c.rest.removeAll()
          c.skipping = true
        }
      } catch { continue }
    }
    return result
  }
}
