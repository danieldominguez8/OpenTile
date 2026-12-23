import ServiceManagement
import SwiftUI

struct Preferences: View {
  @AppStorage("gap") var gap = 0
  @AppStorage("disableHover") var disabled = false
  @State var status = SMAppService.mainApp.status
  @State var error = ""
  var body: some View {
    Form {
      Section("Startup") {
        Toggle(
          "Launch OpenTile at login",
          isOn: Binding(
            get: { status == .enabled || status == .requiresApproval },
            set: { on in
              do {
                if on {
                  try SMAppService.mainApp.register()
                } else {
                  try SMAppService.mainApp.unregister()
                }
                error = ""
              } catch { self.error = error.localizedDescription }
              status = SMAppService.mainApp.status
            }))
        if status == .requiresApproval {
          Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
        }
        if !error.isEmpty { Text(error).foregroundStyle(.red) }
      }
      #if canImport(Sparkle)
        UpdateOptions()
      #endif
      Section("Layout") {
        Toggle(
          "Preview layouts on hover", isOn: Binding(get: { !disabled }, set: { disabled = !$0 }))
        HStack {
          Text("Window gap")
          Slider(value: Binding(get: { Double(gap) }, set: { gap = Int($0) }), in: 0...32, step: 1)
          Text("\(gap) pt").monospacedDigit().frame(width: 48)
        }
        Text(
          "Spacing applies when you next tile a window. Center and Restore keep the original size."
        ).foregroundStyle(.secondary)
      }
    }.formStyle(.grouped).onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in status = SMAppService.mainApp.status }
  }
}
