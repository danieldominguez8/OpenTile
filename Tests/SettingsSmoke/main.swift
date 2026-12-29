import AppKit
import SwiftUI

// Run in an isolated test bundle with the same Settings view and packaged resources.
// Intercept Link activation so this test does not contact the stores or Discord.
let app = NSApplication.shared
let onlyDiscord = CommandLine.arguments.contains("--only-discord")
let candidates = MoreApp.available(macOS: 15, appleSilicon: true)
for item in candidates {
  precondition(item.icon != nil, "Missing packaged icon for \(item.id)")
}
let expected = onlyDiscord ? [] : candidates
let urls = expected.map(\.url) + [MoreAppsSection.discordURL]
let layoutID = "settings.layout.windowGap"
let ids = [layoutID] + (expected.map(\.id) + ["discord"]).map { "settings.moreApps." + $0 }
var opened: [URL] = []
let content = Preferences(otherApps: expected)
  .environment(
    \.openURL,
    OpenURLAction { url in
      opened.append(url)
      if opened == urls {
        print("Verified", ids)
        DispatchQueue.main.async { app.terminate(nil) }
      }
      return .handled
    }
  )
  .frame(width: 550, height: 1200)
let panel = NSWindow(
  contentRect: CGRect(x: 0, y: 0, width: 550, height: 1200), styleMask: .titled, backing: .buffered,
  defer: false)
panel.contentView = NSHostingView(rootView: content)

func rows(in element: AXUIElement) -> [(String, AXUIElement)] {
  var identifier: CFTypeRef?
  AXUIElementCopyAttributeValue(element, kAXIdentifierAttribute as CFString, &identifier)
  if let id = identifier as? String, id == layoutID || id.hasPrefix("settings.moreApps.") {
    return [(id, element)]
  }
  var value: CFTypeRef?
  AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value)
  return (value as? [AXUIElement] ?? []).flatMap { rows(in: $0) }
}
if let flag = CommandLine.arguments.firstIndex(of: "--check") {
  let pid = Int32(CommandLine.arguments[flag + 1])!
  guard let target = NSRunningApplication(processIdentifier: pid),
    target.executableURL == Bundle.main.executableURL
  else { exit(2) }
  let window = AXUIElementCreateApplication(pid)
  var actual: [(String, AXUIElement)] = []
  for _ in 0..<40 {
    actual = rows(in: window)
    if actual.map(\.0) == ids { break }
    Thread.sleep(forTimeInterval: 0.1)
  }
  guard actual.map(\.0) == ids else {
    print("Expected", ids, "found", actual.map(\.0))
    exit(1)
  }
  for (_, row) in actual.dropFirst() {
    guard AXUIElementPerformAction(row, kAXPressAction as CFString) == .success else { exit(1) }
  }
  exit(0)
}
panel.orderBack(nil)
DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
  print("Expected", urls, "opened", opened)
  exit(1)
}
app.run()
