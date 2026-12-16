import AppKit
import SwiftUI

struct Panel: View {
  @ObservedObject var v: Voice
  @ObservedObject var updates = Updates.shared
  @AppStorage("restartWhenIdle") var restart = true

  func choose(_ key: ReferenceWritableKeyPath<Voice, String>, folder: Bool = false) {
    let panel = NSOpenPanel()
    panel.canChooseFiles = !folder
    panel.canChooseDirectories = folder
    panel.allowsMultipleSelection = false
    NSApp.activate(ignoringOtherApps: true)
    guard panel.runModal() == .OK, let url = panel.url else { return }
    if folder {
      guard
        ["config.json", "model.q8.gguf", "tokenizer.json"].allSatisfy({
          FileManager.default.fileExists(atPath: url.appendingPathComponent($0).path)
        })
      else {
        v.status = tr("Incomplete model folder", "Cartella modello incompleta")
        return
      }
    } else if !FileManager.default.isExecutableFile(atPath: url.path) {
      v.status = tr("Choose an executable", "Seleziona un eseguibile")
      return
    }
    v[keyPath: key] = url.path
  }

  var output: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label(tr("Voice", "Voce"), systemImage: "waveform").font(.headline)
        Spacer()
        Picker("", selection: $v.engine) {
          Text("macOS").tag("macOS")
          Text("Phonon · IT").tag("Phonon")
          Text("Kokoro / Custom").tag("Adapter")
        }.labelsHidden().fixedSize()
        Button {
          v.test()
        } label: {
          Image(systemName: "play.fill")
        }.help(tr("Test voice", "Prova voce"))
      }
      if v.engine == "Phonon" {
        Link(
          "Gradium Phonon 40M · CC BY-NC 4.0 ↗",
          destination: URL(string: "https://huggingface.co/gradium/phonon-40m-it/tree/main")!)
        HStack {
          Button(v.runtime.isEmpty ? "ptts…" : "✓ ptts") { choose(\.runtime) }
          Button(tr("Model folder", "Cartella modello") + (v.model.isEmpty ? "…" : " ✓")) {
            choose(\.model, folder: true)
          }
        }
      } else if v.engine == "Adapter" {
        Text(
          tr(
            "Only select a trusted local program. It receives spoken text.",
            "Scegli solo programmi locali fidati. Riceveranno il testo letto.")
        ).fixedSize(horizontal: false, vertical: true)
        Button(
          v.adapter.isEmpty
            ? tr("Choose adapter…", "Scegli adattatore…")
            : "✓ " + (v.adapter as NSString).lastPathComponent
        ) { choose(\.adapter) }
      }
      HStack {
        Text(tr("Speed", "Velocità"))
        Slider(value: $v.speed, in: 0.8...1.6, step: 0.05)
        Text(String(format: "%.2f×", v.speed)).monospacedDigit()
      }
      Toggle(tr("Lower other audio", "Abbassa gli altri suoni"), isOn: $v.duckEnabled)
      if v.duckEnabled {
        HStack {
          Image(systemName: "speaker.wave.1")
          Slider(value: $v.reduction, in: 1...18, step: 1)
          Text("−\(Int(v.reduction)) dB").monospacedDigit()
        }
        if v.duckFailed {
          Text(tr("Unavailable on this output", "Non disponibile su questa uscita"))
            .foregroundStyle(.orange)
        }
      }
    }.padding(14).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 10) {
        Image(systemName: "waveform.circle.fill").font(.system(size: 34)).foregroundStyle(.mint)
        VStack(alignment: .leading) {
          Text("VoiceBar").font(.title2.bold())
          Text(
            !v.started && v.source.isEmpty && v.status == tr("Listening", "In ascolto")
              ? tr("Welcome", "Benvenuto")
              : v.enabled || !v.source.isEmpty
                ? (v.source.isEmpty ? v.status : v.source + " · " + v.status)
                : tr("Off", "Disattivato")
          ).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        if v.started {
          Toggle("", isOn: Binding(get: { v.enabled }, set: { _ in v.toggle() })).labelsHidden()
        }
      }
      if !v.source.isEmpty {
        HStack {
          Button {
            v.pause()
          } label: {
            Image(systemName: v.paused ? "play.fill" : "pause.fill")
          }
          Button {
            v.advance()
          } label: {
            Image(systemName: "forward.end.fill")
          }
          Spacer()
          Text("+\(v.waiting)")
          Button(v.shortcut ? "Stop  ⌥⌘J" : "Stop") { v.stop() }
        }
      }
      if v.settings {
        Toggle(
          tr("Open at login", "Apri al login"), isOn: Binding(get: { v.login }, set: v.selectLogin))
        Divider()
        Toggle(
          tr("Check for updates", "Controlla aggiornamenti"),
          isOn: Binding(
            get: { updates.checks }, set: { updates.updater.automaticallyChecksForUpdates = $0 }))
        Toggle(
          tr("Download automatically", "Scarica automaticamente"),
          isOn: Binding(
            get: { updates.downloads }, set: { updates.updater.automaticallyDownloadsUpdates = $0 })
        ).disabled(!updates.checks)
        Toggle(tr("Restart when idle", "Riavvia durante l’inattività"), isOn: $restart).disabled(
          !updates.checks || !updates.downloads)
        Button(tr("Check now", "Controlla ora")) { updates.check() }.disabled(!updates.ready)
      } else {
        if !v.started {
          Text(
            tr(
              "Read new replies from local session logs. No model download required.",
              "Leggi le nuove risposte dai registri locali. Puoi iniziare senza scaricare modelli.")
          ).fixedSize(horizontal: false, vertical: true)
        }
        HStack {
          Toggle("Codex", isOn: $v.codex)
          Spacer()
          Toggle("Claude Code", isOn: $v.claude)
        }
        Picker("", selection: $v.mode) {
          Text(tr("Alerts", "Avvisi")).tag("brief")
          Text(tr("Read replies", "Leggi risposte")).tag("full")
        }.pickerStyle(.segmented).labelsHidden()
        output
        if !v.started {
          Button {
            v.start()
          } label: {
            Text(tr("Start listening", "Inizia ad ascoltare")).frame(maxWidth: .infinity)
          }.buttonStyle(.borderedProminent).disabled(!v.codex && !v.claude)
        } else if let last = v.last {
          Button {
            v.stop()
            v.receive([last])
          } label: {
            Label(
              tr("Replay", "Ripeti") + " · " + last.source, systemImage: "arrow.counterclockwise")
          }.disabled(!v.enabled)
        }
      }
      Divider()
      HStack {
        Button {
          v.settings.toggle()
        } label: {
          Label(
            v.settings ? tr("Back", "Indietro") : tr("Settings", "Impostazioni"),
            systemImage: v.settings ? "chevron.left" : "gearshape")
        }
        Spacer()
        Link(tr("Guide", "Guida"), destination: URL(string: "https://github.com/mdrzn/voicebar")!)
        Button(tr("Quit", "Esci")) { NSApp.terminate(nil) }
      }.buttonStyle(.plain).foregroundStyle(.secondary)
    }.toggleStyle(.switch).controlSize(.small).tint(.mint).padding(18).frame(width: 358)
      .onAppear { v.panelOpen = true }.onDisappear { v.panelOpen = false }
  }
}
