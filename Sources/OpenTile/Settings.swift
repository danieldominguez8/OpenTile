import ServiceManagement
import SwiftUI

struct Preferences: View {
  var otherApps = MoreApp.current
  var editDragRegions: () -> Void = {}
  var editShiftLayout: () -> Void = {}
  @AppStorage("neighborSnap") var magnet = false
  @AppStorage("rememberAppSize") var memory = false
  @AppStorage("fillClosedTile") var expand = false
  @AppStorage("gap") var gap = 0
  @AppStorage("disableHover") var disabled = false
  @State var status = SMAppService.mainApp.status
  @State var error = ""
  @AppStorage("pointerControls") var pointerControls = false
  @AppStorage("roomyMenu") var roomy = false
  @AppStorage("snapSound") var sound = false
  @AppStorage("previewColor") var color = 0
  @AppStorage("previewOpacity") var opacity = 0.28
  func invalidateSizeWrites() {
    NotificationCenter.default.post(name: Notification.Name("OpenTileResetSizeWrites"), object: nil)
  }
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
        Button("Drag regions…", action: editDragRegions)
          .accessibilityIdentifier("settings.dragRegions")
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
      Section("Smart windows") {
        Toggle("Snap to nearby windows", isOn: $magnet)
          .accessibilityIdentifier("settings.neighbors")
        Text("Drag within 12 points of a window to align its edges. Your gap is preserved.").font(
          .callout
        ).foregroundStyle(.secondary)
        Toggle("Fill space when a tile closes", isOn: $expand)
          .accessibilityIdentifier("settings.expand")
        Text("When two arranged windows share a full edge, closing one can expand the other.").font(
          .callout
        ).foregroundStyle(.secondary)
        Toggle("Remember sizes by app", isOn: $memory)
          .accessibilityIdentifier("settings.memory")
        Text(
          "Restore the last size set by OpenTile on launch. App rules and Composer take priority."
        ).font(.callout).foregroundStyle(.secondary)
        Button("Forget saved sizes") {
          UserDefaults.standard.removeObject(forKey: "appSizes")
          invalidateSizeWrites()
        }
      }.onChange(of: expand) { _ in
        NotificationCenter.default.post(
          name: Notification.Name("OpenTileResetNeighbors"), object: nil)
      }.onChange(of: memory) { _ in invalidateSizeWrites() }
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
        Button("Shift while dragging…", action: editShiftLayout)
          .accessibilityIdentifier("settings.shiftDrag")
        Text(
          "Choose a region layout, the floating palette, or turn off Shift actions."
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
