import Cocoa
import SwiftUI

extension Controller: NSPopoverDelegate {
  func setupStatusButton() {
    guard let button = item.button else { return }
    button.target = self
    button.action = #selector(openFromMenuBar(_:))
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    column.behavior = .transient
    column.animates = false
    column.delegate = self
  }

  @objc func openFromMenuBar(_ button: NSStatusBarButton) {
    let event = NSApp.currentEvent
    if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
      column.close()
      menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 4), in: button)
      return
    }
    if column.isShown {
      column.close()
      return
    }
    guard AXIsProcessTrusted() else {
      welcome()
      return
    }
    if panel?.isVisible != true { captured = Window() }
    panel?.close()
    let height = min(836, (button.window?.screen?.visibleFrame.height ?? 820) - 38)
    let view = CompactColumn().frame(width: 296, height: height)
    column.contentViewController = NSHostingController(rootView: view)
    column.contentSize = NSSize(width: 296, height: height)
    column.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
  }
  func popoverDidClose(_ notification: Notification) { hideHover() }
}
