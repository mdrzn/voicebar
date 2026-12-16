import AVFoundation
import AppKit
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

@MainActor final class Voice: NSObject, ObservableObject, AVAudioPlayerDelegate {
  @Published var enabled = true
  @Published var locked = false
  @Published var source = ""
  @Published var paused = false
  @Published var status = tr("Listening", "In ascolto")
  @Published var waiting = 0
  @Published var last: Reply?
  @Published var codex = true {
    didSet {
      defaults.set(codex, forKey: "codex")
      prune()
    }
  }
  @Published var claude = true {
    didSet {
      defaults.set(claude, forKey: "claude")
      prune()
    }
  }
  @Published var mode = "brief" {
    didSet {
      defaults.set(mode, forKey: "mode")
      stop()
    }
  }
  @Published var speed = 1.0 {
    didSet {
      defaults.set(speed, forKey: "speed")
      player?.rate = Float(speed)
    }
  }
  @Published var login = SMAppService.mainApp.status == .enabled
  private let defaults = UserDefaults.standard

  private let work = DispatchQueue(label: "voicebar.watch", qos: .utility)
  private var timer: DispatchSourceTimer?
  private var hotkey: EventHotKeyRef?
  @Published var shortcut = false
  private var pending = [Reply]()
  private var pieces = [String]()
  private var player: AVAudioPlayer?
  let duck = Ducking()
  @Published var duckEnabled = true {
    didSet {
      defaults.set(duckEnabled, forKey: "duckEnabled")
      adjustMusic()
    }
  }
  @Published var reduction = 6.0 {
    didSet {
      defaults.set(reduction, forKey: "reduction")
      adjustMusic()
    }
  }
  @Published var duckFailed = false

  private func adjustMusic() {
    guard duckEnabled, player != nil, !paused else {
      duck.end()
      return
    }
    _ = duck.begin(decibels: reduction)
    duckFailed = !duck.active
  }

  private func startAudio(_ p: AVAudioPlayer) {
    guard p.prepareToPlay() else {
      fail()
      return
    }
    let delay = duckEnabled ? duck.begin(decibels: reduction) : 0
    duckFailed = duckEnabled && !duck.active
    let ok = delay > 0 ? p.play(atTime: p.deviceCurrentTime + delay) : p.play()
    if !ok { fail() }
  }
  private var next: Data?
  private var job: Process?
  private var number = 0
  private var total = 0
  private var cache: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("io.github.mdrzn.VoiceBar")
  }
  static var shared: Voice?

  @Published var settings = false
  var panelOpen = false
  @Published var engine = "macOS" {
    didSet {
      defaults.set(engine, forKey: "engine")
      stop()
    }
  }
  @Published var language = "it" {
    didSet {
      defaults.set(language, forKey: "language")
      stop()
    }
  }
  @Published var model = "" {
    didSet {
      defaults.set(model, forKey: "model")
      stop()
    }
  }
  @Published var adapter = "" {
    didSet {
      defaults.set(adapter, forKey: "adapter")
      stop()
    }
  }
  @Published var started = false

  override init() {
    super.init()
    defaults.register(defaults: ["codex": true, "claude": true, "speed": 1.0])
    codex = defaults.bool(forKey: "codex")
    claude = defaults.bool(forKey: "claude")
    duckEnabled = defaults.object(forKey: "duckEnabled") as? Bool ?? true
    reduction = min(18, max(1, defaults.object(forKey: "reduction") as? Double ?? 6))
    speed = min(1.6, max(0.8, defaults.double(forKey: "speed")))

    mode = defaults.string(forKey: "mode") ?? "brief"
    language = defaults.string(forKey: "language") ?? "it"
    engine = defaults.string(forKey: "engine") ?? "macOS"
    for (key, path) in [
      ("model", \Voice.model), ("adapter", \Voice.adapter),
    ] {
      self[keyPath: path] = defaults.string(forKey: key) ?? ""
    }
    enabled = !defaults.bool(forKey: "disabled")
    Self.shared = self
    try? FileManager.default.createDirectory(
      at: cache, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    for f
      in (try? FileManager.default.contentsOfDirectory(at: cache, includingPropertiesForKeys: nil))
      ?? [] where ["wav", "aiff"].contains(f.pathExtension)
    { try? FileManager.default.removeItem(at: f) }
    let dc = DistributedNotificationCenter.default()
    dc.addObserver(
      self, selector: #selector(lock), name: NSNotification.Name("com.apple.screenIsLocked"),
      object: nil)
    dc.addObserver(
      self, selector: #selector(unlock), name: NSNotification.Name("com.apple.screenIsUnlocked"),
      object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(stop), name: NSWorkspace.willSleepNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(stop), name: NSApplication.willTerminateNotification, object: nil)
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        DispatchQueue.main.async { Voice.shared?.stop() }
        return noErr
      }, 1, &spec, nil, nil)
    shortcut =
      RegisterEventHotKey(
        UInt32(kVK_ANSI_J), UInt32(cmdKey | optionKey),
        EventHotKeyID(signature: 0x5642_5231, id: 1), GetApplicationEventTarget(), 0, &hotkey)
      == noErr

    if defaults.bool(forKey: "started") { start() }
  }

  func start() {
    guard !started else { return }
    started = true
    defaults.set(true, forKey: "started")
    let clock = DispatchSource.makeTimerSource(queue: work)
    var monitor: Sessions?
    var previous = [Bool]()
    let prefs = defaults
    clock.schedule(deadline: .now(), repeating: 2, leeway: .milliseconds(350))
    clock.setEventHandler { [weak self] in
      let flags = ["codex", "claude"].map {
        prefs.bool(forKey: $0) && !prefs.bool(forKey: "disabled")
      }
      if flags != previous {
        monitor = Sessions()
        previous = flags
      }
      guard let entries = monitor?.poll(codexEnabled: flags[0], claudeEnabled: flags[1]) else {
        return
      }
      guard !entries.isEmpty else { return }
      DispatchQueue.main.async { self?.receive(entries) }
    }
    timer = clock
    clock.resume()
  }

  func receive(_ items: [Reply]) {
    guard enabled, !locked else { return }
    pending.append(contentsOf: items.filter { permitted($0.source) })
    pending = Array(pending.suffix(12))
    waiting = pending.count
    if source.isEmpty { advance() }
  }
  func prune() {
    pending.removeAll { !permitted($0.source) }
    waiting = pending.count
    if let last, !permitted(last.source) { self.last = nil }
    if !permitted(source) { advance() }
  }
  func test() {
    stop()
    if engine == "Phonon" {
      play("VoiceBar", Reply(source: "VoiceBar", text: "", id: "").notice(language: language))
      return
    }
    play(
      "VoiceBar",
      tr(
        "VoiceBar is ready. Your replies stay on this Mac.",
        "VoiceBar è pronto. Le risposte rimangono sul Mac."))
  }
  @objc func lock() {
    locked = true
    stop()
    last = nil
  }
  @objc func unlock() { locked = false }
  func toggle() {
    enabled.toggle()
    defaults.set(!enabled, forKey: "disabled")
    stop()
  }
  func selectLogin(_ on: Bool) {
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    } catch { status = tr("Check Login Items", "Controlla Elementi login") }
    login = SMAppService.mainApp.status == .enabled
  }
  func permitted(_ name: String) -> Bool {
    name == "Codex" ? codex : name == "Claude" ? claude : true
  }
  private func clear() {
    if let job, job.isRunning { job.terminate() }
    duck.end()
    job = nil
    player?.stop()
    player = nil
    next = nil
    pieces = []
    paused = false
    source = ""
    status = tr("Listening", "In ascolto")
  }
  @objc func stop() {
    pending = []
    waiting = 0
    clear()
  }
  func advance() {
    clear()
    guard !pending.isEmpty else { return }

    let item = pending.removeFirst()
    waiting = pending.count
    last = item
    play(
      item.source,
      mode == "full" && !item.text.isEmpty
        ? item.source + ". " + item.text
        : (engine == "Phonon" ? item.notice(language: language) : item.notice))
  }
  func pause() {
    paused.toggle()
    if paused {
      player?.pause()
      duck.end()
    } else if let player {
      startAudio(player)
    } else {
      pump()
    }
  }
  private func play(_ name: String, _ text: String) {
    guard !locked else { return }
    pieces = segments(text)
    total = pieces.count
    number = 0
    source = name
    status = tr("Preparing…", "Preparo la voce…")
    pump()
  }
  private func fail() {
    stop()
    status = tr("Audio error · check voice setup", "Errore audio · riprova")
  }
  private func pump() {
    guard !paused && !locked else { return }
    if player == nil, let audio = next {
      next = nil
      do {
        let p = try AVAudioPlayer(data: audio)
        p.delegate = self
        p.enableRate = true
        p.rate = Float(speed)
        player = p
        number += 1
        status = total > 1 ? "\(number) / \(total)" : tr("Speaking", "In lettura")
        startAudio(p)
        guard player != nil else { return }
      } catch {
        fail()
        return
      }
    }
    if job != nil || next != nil { return }
    if pieces.isEmpty {
      if player == nil { advance() }
      return
    }

    let output = cache.appendingPathComponent(
      UUID().uuidString + (engine == "macOS" ? ".aiff" : ".wav"))
    let process = Process()
    let text = pieces.removeFirst()
    let input = Pipe()
    if engine == "Phonon" {
      guard !model.isEmpty else {
        fail()
        return
      }
      process.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/ptts")
      process.arguments = [
        "--model", model, "--weights", "model.q8.gguf", "--threads", "4", "--lang", language, "-o",
        output.path, "--", text,
      ]
      process.standardInput = FileHandle.nullDevice
    } else {
      if engine != "macOS" && adapter.isEmpty {
        fail()
        return
      }
      process.executableURL = URL(fileURLWithPath: engine == "macOS" ? "/usr/bin/say" : adapter)
      process.arguments = engine == "macOS" ? ["-o", output.path] : [output.path]
      process.standardInput = input
    }
    process.environment = [
      "HF_HUB_OFFLINE": "1", "RUST_LOG": "off", "HOME": NSHomeDirectory(),
      "TMPDIR": NSTemporaryDirectory(), "PATH": "/usr/bin:/bin:/opt/homebrew/bin:/usr/local/bin",
    ]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    process.terminationHandler = { [weak self] p in
      let data = try? Data(contentsOf: output)
      try? FileManager.default.removeItem(at: output)
      DispatchQueue.main.async {
        guard let self, self.job === p else { return }
        self.job = nil
        guard p.terminationStatus == 0, let data else {
          self.fail()
          return
        }
        self.next = data
        self.pump()
      }
    }
    job = process
    do {
      try process.run()
      if engine != "Phonon" {
        try input.fileHandleForWriting.write(contentsOf: Data((text + "\n").utf8))
        try input.fileHandleForWriting.close()
      }
    } catch { fail() }
  }
  nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
    audioPlayerDidFinishPlaying(player, successfully: false)
  }
  nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
    let token = ObjectIdentifier(p)
    DispatchQueue.main.async { [weak self] in
      guard let self, let current = self.player, ObjectIdentifier(current) == token else { return }
      self.player = nil
      if flag {
        if self.next == nil { self.duck.betweenPhrases() }
        self.pump()
      } else {
        self.fail()
      }
    }
  }
}

@main struct VoiceBar: App {
  @StateObject var voice = Voice()
  var body: some Scene {
    MenuBarExtra {
      Panel(v: voice)
    } label: {
      Image(
        systemName: !voice.source.isEmpty
          ? (voice.paused ? "pause.circle" : "speaker.wave.2.fill")
          : (voice.enabled ? "waveform.circle" : "speaker.slash"))
    }.menuBarExtraStyle(.window)
  }
}
