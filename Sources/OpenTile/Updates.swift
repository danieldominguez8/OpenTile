#if canImport(Sparkle)
  import Cocoa
  import Sparkle
  import SwiftUI
  let updater = SPUStandardUpdaterController(
    startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
  struct UpdateOptions: View {
    @State var enabled = updater.updater.automaticallyChecksForUpdates
    var body: some View {
      Section("Updates") {
        Toggle("Check automatically", isOn: $enabled).onChange(of: enabled) {
          updater.updater.automaticallyChecksForUpdates = $0
        }
        Button("Check for updates…") { updater.checkForUpdates(nil) }
        Text("Checking for updates contacts GitHub.").foregroundStyle(.secondary)
      }
    }
  }
#endif
