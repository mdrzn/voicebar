import SwiftUI

@MainActor final class Library: ObservableObject {
  static let shared = Library()
  let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("io.github.mdrzn.VoiceBar/Models")
  @Published var open = false
  @Published var language = tr("en", "it")
  @Published var token = ""
  @Published var message = ""
  @Published var busy = false
  @Published var confirm = false
  private var task: Task<Void, Never>?
  var pack: Pack { language == "it" ? .it : .multilingual }
  func activate(_ v: Voice) {
    v.model = pack.folder(root).path
    v.language = language
    v.engine = "Phonon"
    open = false
    token = ""
  }
  func download(_ v: Voice) {
    guard !busy else { return }
    let secret = token.trimmingCharacters(in: .whitespacesAndNewlines)
    token = ""
    guard secret.hasPrefix("hf_"), secret.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" })
    else {
      message = tr(
        "Enter a Hugging Face read token.", "Inserisci un token di lettura Hugging Face.")
      return
    }
    busy = true
    let selected = pack
    task = Task {
      let config = URLSessionConfiguration.ephemeral
      config.urlCache = nil
      config.httpCookieStorage = nil
      config.urlCredentialStorage = nil
      let session = URLSession(configuration: config)
      let hub = Hub()
      defer {
        session.invalidateAndCancel()
        busy = false
        task = nil
      }
      do {
        try await selected.install(
          root: root,
          fetch: { url in
            try await hub.fetch(url, token: secret, session: session)
          },
          progress: { index in
            await MainActor.run {
              self.message = "\(index+1)/5 · " + selected.manifest.files[index].name
            }
          })
        message = ""
        if open && pack == selected { activate(v) }
      } catch {
        if Task.isCancelled {
          message = ""
          return
        }
        switch error {
        case DownloadError.access:
          message = tr(
            "Accept access on the model page and check token permissions.",
            "Accetta le condizioni del modello e controlla i permessi del token.")
        case DownloadError.integrity:
          message = tr("File verification failed.", "Verifica file non riuscita.")
        default:
          message = tr(
            "Download failed. Check your connection and disk space.",
            "Download fallito. Verifica connessione e spazio su disco.")
        }
      }
    }
  }
  func cancel() { task?.cancel() }
  func delete(_ v: Voice) {
    confirm = false
    do {
      try pack.remove(root)
      if v.model == pack.folder(root).path {
        if v.engine == "Phonon" { v.engine = "macOS" }
        v.model = ""
      }
      message = tr("Moved to Trash.", "Spostato nel Cestino.")
    } catch { message = tr("Could not move to Trash.", "Impossibile spostare nel Cestino.") }
  }
}

struct Catalog: View {
  @ObservedObject var v: Voice
  @ObservedObject var store = Library.shared
  var body: some View {
    let pack = store.pack
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Label(tr("Voice models", "Modelli vocali"), systemImage: "waveform").font(.headline)
        Spacer()
        Picker("", selection: $store.language) {
          ForEach(["it", "en", "fr", "de", "es", "pt"], id: \.self) { code in
            Text(
              [
                "it": "Italiano", "en": "English", "fr": "Français", "de": "Deutsch",
                "es": "Español", "pt": "Português",
              ][code]!
            ).tag(code)
          }
        }.fixedSize().labelsHidden().disabled(store.busy)
          .onChange(of: store.language) {
            store.confirm = false
            store.message = ""
            store.token = ""
          }
      }
      VStack(alignment: .leading, spacing: 9) {
        Text(pack.title).font(.headline)
        Text(pack.languages.joined(separator: " · ").uppercased() + "     75.2 MB   ·   Q8")
          .monospacedDigit().foregroundStyle(.secondary)
        Link(
          "Gradium · CC BY-NC 4.0 ↗",
          destination: URL(string: "https://creativecommons.org/licenses/by-nc/4.0/")!)
        if store.busy {
          HStack {
            ProgressView().controlSize(.small)
            Spacer()
            Button(tr("Cancel", "Annulla")) { store.cancel() }
          }
        } else if pack.managed(store.root) {
          if !pack.installed(store.root) {
            Text(
              tr(
                "Incomplete model. Remove it to download again.",
                "Modello incompleto. Rimuovilo per scaricarlo di nuovo.")
            ).fixedSize(horizontal: false, vertical: true)
          }
          if store.confirm {
            Text(
              tr(
                "Move this model to Trash for all its languages?",
                "Spostare il modello nel Cestino per tutte le sue lingue?")
            ).fixedSize(horizontal: false, vertical: true)
            HStack {
              Button(tr("Cancel", "Annulla")) { store.confirm = false }
              Button(tr("Move to Trash", "Sposta nel Cestino"), role: .destructive) {
                store.delete(v)
              }
            }
          } else {
            HStack {
              Button(tr("Use voice", "Usa voce")) { store.activate(v) }.buttonStyle(
                .borderedProminent
              ).disabled(!pack.installed(store.root))
              Spacer()
              Button {
                store.confirm = true
              } label: {
                Image(systemName: "trash")
              }
            }
          }
        } else {
          Divider()
          Link(
            tr("1. Accept terms on Hugging Face ↗", "1. Accetta i termini su Hugging Face ↗"),
            destination: pack.page)
          Link(
            tr("2. Create a read token ↗", "2. Crea un token di lettura ↗"),
            destination: URL(string: "https://huggingface.co/settings/tokens")!)
          SecureField("hf_…", text: $store.token).textFieldStyle(.roundedBorder)
          Text(
            tr(
              "Used for this download only. Audio stays local.",
              "Token valido qui solo per questo download. L’audio resta locale.")
          ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          Button {
            store.download(v)
          } label: {
            Label(tr("Download and use", "Scarica e usa"), systemImage: "arrow.down.circle").frame(
              maxWidth: .infinity)
          }.buttonStyle(.borderedProminent).disabled(store.token.isEmpty)
        }
        if !store.message.isEmpty {
          Text(store.message).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
      }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(
        .primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
    }
  }
}
