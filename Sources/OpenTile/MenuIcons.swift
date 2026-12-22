import Cocoa
import Layout

extension Tile {
  var menuIcon: NSImage? {
    if self == .restore {
      return NSImage(systemSymbolName: "arrow.uturn.backward", accessibilityDescription: nil)
    }
    let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
      let border = NSBezierPath(
        roundedRect: NSRect(x: 0.75, y: 0.75, width: 20.5, height: 16.5),
        xRadius: 3, yRadius: 3)
      NSColor.black.withAlphaComponent(0.65).setStroke()
      border.lineWidth = 1.25
      border.stroke()
      let canvas = NSRect(x: 3, y: 3, width: 16, height: 12)
      guard let area = self.frame(in: canvas) else { return false }
      NSColor.black.setFill()
      NSBezierPath(roundedRect: area, xRadius: 1, yRadius: 1).fill()
      return true
    }
    image.isTemplate = true
    return image
  }
}
