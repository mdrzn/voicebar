import AppKit
import SwiftUI

#if canImport(Sparkle)
  import Sparkle
  import Combine

  @MainActor final class Updates: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = Updates()
    lazy var controller = SPUStandardUpdaterController(
      startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
    var updater: SPUUpdater { controller.updater }
    @Published private(set) var ready = false
    @Published private(set) var checks = false
    @Published private(set) var downloads = false

    private override init() {
      super.init()
      controller.startUpdater()
      updater.publisher(for: \.canCheckForUpdates).receive(on: RunLoop.main).assign(to: &$ready)
      updater.publisher(for: \.automaticallyChecksForUpdates).receive(on: RunLoop.main).assign(
        to: &$checks)
      updater.publisher(for: \.automaticallyDownloadsUpdates).receive(on: RunLoop.main).assign(
        to: &$downloads)
    }

    private let restart = IdleRestart()
    private var safeToRelaunch: Bool {
      guard let app = Voice.shared else { return false }
      return !Library.shared.busy && !app.panelOpen && app.source.isEmpty && app.waiting == 0
    }

    // Sparkle supplies this callback only after staging an automatic update.
    func updater(
      _ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
      immediateInstallationBlock install: @escaping () -> Void
    ) -> Bool {
      guard IdleRestart.enabled else { return false }
      restart.schedule(
        when: { [weak self] in
          guard let self else { return false }
          return self.updater.automaticallyChecksForUpdates
            && self.updater.automaticallyDownloadsUpdates && self.safeToRelaunch
        }, install: install)
      return true
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
      restart.cancel()
    }

    func check() {
      guard updater.canCheckForUpdates else { return }
      controller.checkForUpdates(nil)
    }
  }
#endif
