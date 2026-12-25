import ServiceManagement
import SwiftUI

struct Preferences: View {
  var otherApps = MoreApp.current
  @AppStorage("gap") var gap = 0
  @AppStorage("disableHover") var disabled = false
  @State var status = SMAppService.mainApp.status
  @State var error = ""
  @AppStorage("pointerControls") var pointerControls = false
  @AppStorage("snapPalette") var palette = false
  @AppStorage("roomyMenu") var roomy = false
  @AppStorage("snapSound") var sound = false
  @AppStorage("previewColor") var color = 0
  @AppStorage("previewOpacity") var opacity = 0.28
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
            .accessibilityIdentifier("settings.layout.windowGap")
          Text("\(gap) pt").monospacedDigit().frame(width: 48)
        }
        Text(
          "Spacing applies when you next tile a window. Center and Restore keep the original size."
        ).foregroundStyle(.secondary)
      }
      Section("Appearance") {
        Toggle("Larger menu rows", isOn: $roomy)
        Toggle("Play a sound after arranging", isOn: $sound)
        Picker("Preview color", selection: $color) {
          Text("System").tag(0)
          Text("Blue").tag(1)
          Text("Teal").tag(2)
          Text("Orange").tag(3)
          Text("Purple").tag(4)
        }
        Slider(value: $opacity, in: 0.1...0.7, step: 0.05) { Text("Preview opacity") }
      }
      Section("Mouse controls") {
        Toggle("Floating palette", isOn: $palette)
        Text(
          "With drag snapping enabled, hold Shift while dragging a title bar. Release over a layout to apply it."
        ).font(.callout).foregroundStyle(.secondary)
        Toggle("Move or resize with modifiers", isOn: $pointerControls)
          .onChange(of: pointerControls) { _ in
            NotificationCenter.default.post(
              name: Notification.Name("OpenTilePointerChanged"), object: nil)
          }
        Text(
          "Hold Control and Option while dragging inside the active window. Add Shift before dragging to resize. Release the modifiers first to cancel."
        ).font(.callout).foregroundStyle(.secondary)
      }
      MoreAppsSection(apps: otherApps)
    }.formStyle(.grouped).onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in status = SMAppService.mainApp.status }
  }
}
