import Cocoa
import Layout
import SwiftUI

struct PointerEdit {
  let window: Window
  let start: CGRect
  let mouse: CGPoint
  let resizing: Bool
  var cancelled = false
}

// This tap is opt-in. Only intercept a modified drag in the focused window.
// Use mouse events only. No key event or input history is collected.
extension Controller {
  @objc func configurePointer() {
    if let tap = pointerTap {
      CFMachPortInvalidate(tap)
      pointerTap = nil
    }
    pointerEdit = nil
    if pending == nil && hovering == nil { preview.orderOut(nil) }
    guard prefs.bool(forKey: "pointerControls"), AXIsProcessTrusted() else { return }
    let mask = [CGEventType.leftMouseDown, .leftMouseDragged, .leftMouseUp].reduce(CGEventMask(0)) {
      $0 | (1 << $1.rawValue)
    }
    guard
      let tap = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
        eventsOfInterest: mask,
        callback: { _, type, event, _ in
          if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            controller.pointerEdit = nil
            controller.preview.orderOut(nil)
            if type == .tapDisabledByUserInput {
              prefs.set(false, forKey: "pointerControls")
              DispatchQueue.main.async { controller.configurePointer() }
            } else if let tap = controller.pointerTap {
              CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
          }
          return controller.editPointer(type, event) ? nil : Unmanaged.passUnretained(event)
        }, userInfo: nil)
    else {
      prefs.set(false, forKey: "pointerControls")
      return
    }
    pointerTap = tap
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
  }
  func editPointer(_ type: CGEventType, _ event: CGEvent) -> Bool {
    let p = event.location
    let modifiers = event.flags.intersection([
      .maskControl, .maskAlternate, .maskShift, .maskCommand,
    ])
    let required: CGEventFlags = [.maskControl, .maskAlternate]
    if type == .leftMouseDown {
      pointerEdit = nil
      guard modifiers == required || modifiers == required.union(.maskShift),
        !column.isShown, panel?.isVisible != true, let window = Window(), let start = window.frame,
        start.contains(p)
      else { return false }
      var hit: AXUIElement?
      var hitWindow: CFTypeRef?
      guard
        AXUIElementCopyElementAtPosition(
          AXUIElementCreateSystemWide(), Float(p.x), Float(p.y), &hit) == .success,
        let hit
      else { return false }
      if !CFEqual(hit, window.element) {
        guard
          AXUIElementCopyAttributeValue(hit, kAXWindowAttribute as CFString, &hitWindow)
            == .success,
          let hitWindow, CFEqual(hitWindow, window.element)
        else { return false }
      }
      interruptComposition()
      pointerEdit = PointerEdit(
        window: window, start: start, mouse: p, resizing: modifiers.contains(.maskShift))
      return true
    }
    guard var edit = pointerEdit else { return false }
    let done = type == .leftMouseUp
    defer {
      if done {
        pointerEdit = nil
        preview.orderOut(nil)
      }
    }
    if modifiers != (edit.resizing ? required.union(.maskShift) : required) {
      edit.cancelled = true
      pointerEdit = edit
    }
    guard !edit.cancelled,
      let s = edit.resizing
        ? screenFor(edit.start) : NSScreen.screens.first(where: { convert($0.frame).contains(p) })
    else {
      preview.orderOut(nil)
      return true
    }
    let dx = p.x - edit.mouse.x
    let dy = p.y - edit.mouse.y
    guard hypot(dx, dy) > 3 else {
      preview.orderOut(nil)
      return true
    }
    let frame = Arrange.drag(edit.start, dx: dx, dy: -dy, resizing: edit.resizing)
    let target = Arrange.fit(frame, in: convert(s.visibleFrame))
    if done {
      let window = edit.window
      DispatchQueue.main.async { [weak self] in
        guard let active = Window(), CFEqual(active.element, window.element) else { return }
        self?.place([Placement(window, s, target)])
      }
    } else {
      previewStyle()
      preview.setFrame(convert(target), display: true)
      preview.orderFrontRegardless()
    }
    return true
  }
  func hidePalette() {
    palettePanel?.orderOut(nil)
    palettePanel = nil
    paletteRects = []
    paletteTiles = []
  }
  func paletteChoice(_ point: CGPoint, screen: NSScreen) -> Tile? {
    if palettePanel == nil {
      let saved = TileMenuOrder(raw: prefs.string(forKey: "menuOrder") ?? "").favorites.filter {
        $0 != .restore && $0 != .center
      }
      paletteTiles =
        saved.isEmpty
        ? [.left, .right, .top, .bottom, .wideLeft, .wideRight, .fill] : Array(saved.prefix(8))
      let width = CGFloat(paletteTiles.count) * 58 + 12
      let b = screen.visibleFrame
      let y = point.y > b.minY + 90 ? point.y - 82 : point.y + 22
      let r = Arrange.fit(CGRect(x: point.x - width / 2, y: y, width: width, height: 60), in: b)
      let pane = NSPanel(
        contentRect: r, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
        defer: false)
      pane.backgroundColor = .clear
      pane.isOpaque = false
      pane.ignoresMouseEvents = true
      pane.level = .statusBar
      paletteRects = paletteTiles.indices.map {
        CGRect(x: r.minX + 6 + CGFloat($0) * 58, y: r.minY, width: 58, height: 60)
      }
      pane.contentView = NSHostingView(
        rootView: HStack(spacing: 0) {
          ForEach(paletteTiles, id: \.self) { tile in
            Diagram(tile: tile).scaleEffect(0.81).frame(width: 58, height: 60)
          }
        }.padding(.horizontal, 6).background(
          .regularMaterial, in: RoundedRectangle(cornerRadius: 14)))
      pane.orderFrontRegardless()
      palettePanel = pane
    }
    return paletteRects.firstIndex { $0.contains(point) }.map { paletteTiles[$0] }
  }
}
