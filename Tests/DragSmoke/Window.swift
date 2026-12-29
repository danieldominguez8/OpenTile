import AppKit

// A disposable window for the opt-in drag test. Never use the user's frontmost app.
let application = NSApplication.shared
application.setActivationPolicy(.accessory)
guard let frame = NSScreen.screens.first?.visibleFrame else { exit(2) }
let window = NSWindow(
  contentRect: NSRect(x: frame.minX + 120, y: frame.minY + 145, width: 390, height: 220),
  styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
window.title = "OpenTile drag test"
window.isReleasedWhenClosed = false
window.orderBack(nil)
var peer: NSWindow?
if CommandLine.arguments.contains("--pair") {
  peer = NSWindow(
    contentRect: window.frame.offsetBy(dx: 40, dy: 40),
    styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
  peer?.isReleasedWhenClosed = false
  peer?.orderBack(nil)
}
var replacement: NSWindow?
if CommandLine.arguments.contains("--replacement") {
  replacement = NSWindow(
    contentRect: window.frame.offsetBy(dx: 90, dy: 90),
    styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
  replacement?.isReleasedWhenClosed = false
  replacement?.orderBack(nil)
}
Timer.scheduledTimer(withTimeInterval: 30, repeats: false) { _ in application.terminate(nil) }
application.run()
