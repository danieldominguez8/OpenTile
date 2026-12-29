import Layout
import SwiftUI

struct Welcome: View {
  @AppStorage("lastAccessCheck") var allowed = false
  var body: some View {
    VStack(spacing: 18) {
      HStack(spacing: 12) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 54, height: 54)
        VStack(alignment: .leading, spacing: 3) {
          Text("OpenTile").font(.system(size: 24, weight: .bold, design: .rounded))
          if allowed {
            Label("Window control enabled", systemImage: "checkmark.circle.fill").foregroundStyle(
              .green)
          } else {
            Text("Welcome to OpenTile").foregroundStyle(.secondary)
          }
        }
        Spacer()
      }
      if allowed {
        HStack(spacing: 10) {
          ForEach([Tile.left, .right, .fill], id: \.self) { t in
            Card(index: Tile.allCases.firstIndex(of: t)!).disabled(controller.captured == nil)
          }
        }
        Text("Focus a window and press Control–Option–Space to pick a layout.")
          .multilineTextAlignment(.center)
        HStack {
          Button("Done") { finish() }.keyboardShortcut(.cancelAction)
          Button("Layout picker…") {
            prefs.set(true, forKey: "welcomed")
            controller.showPicker()
          }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        }
      } else {
        Text(
          "OpenTile needs Accessibility permission to move and resize windows. Window positions and saved layouts stay on this Mac."
        )
        Text(
          "In Privacy & Security, enable OpenTile under Accessibility or Device Control and Data Access."
        ).foregroundStyle(.secondary)
        HStack {
          Button("Done") { finish() }.keyboardShortcut(.cancelAction)
          WindowControlSettingsButton()
          Button("Request access") { controller.authorize() }.buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
      }
    }.controlSize(.large).padding(32).padding(.top, 18).frame(width: 540, height: 350)
      .background(Color(nsColor: .windowBackgroundColor))
      .background(.regularMaterial)
  }
  func finish() {
    prefs.set(true, forKey: "welcomed")
    controller.panel?.close()
  }
}

struct WindowControlSettingsButton: View {
  var body: some View {
    Button("Open System Settings") {
      NSWorkspace.shared.open(
        URL(
          string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
  }
}
