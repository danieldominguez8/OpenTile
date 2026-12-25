import Cocoa
import Layout

enum Action: Int, CaseIterable {
  case previous, next, swap, undo, focusMode, zone1, zone2, zone3
  var title: String {
    [
      "Previous display", "Next display", "Swap nearest window", "Undo arrangement", "Focus mode",
      "Zone 1", "Zone 2", "Zone 3",
    ][rawValue]
  }
}

extension Controller {
  var gap: CGFloat { CGFloat(UserDefaults.standard.integer(forKey: "gap")) }

  func record(_ group: [(Window, CGRect)]) {
    guard !group.isEmpty else { return }
    undoStack.append(group)
    if undoStack.count > 30 { undoStack.removeFirst() }
  }
  func undoArrangement() {
    interruptComposition()
    guard let group = undoStack.popLast() else {
      NSSound.beep()
      return
    }
    for (window, rect) in group where window.frame != nil { safeRestore(window, rect) }
  }

  func run(_ action: Action, window: Window, frame: CGRect, screen: NSScreen) {
    switch action {
    case .previous, .next:
      let screens = NSScreen.screens.sorted {
        ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY)
      }
      guard screens.count > 1, let i = screens.firstIndex(of: screen) else {
        NSSound.beep()
        return
      }
      let dest = convert(
        screens[(i + (action == .next ? 1 : screens.count - 1)) % screens.count].visibleFrame)
      record([(window, frame)])
      remember(window, frame)
      window.move(transferred(frame, from: convert(screen.visibleFrame), to: dest), within: dest)
    case .swap:
      let candidates = windows().compactMap { _, w -> (Window, CGRect, CGFloat)? in
        guard !CFEqual(w.element, window.element), let other = w.frame, screenFor(other) == screen,
          other != frame
        else { return nil }
        let area = frame.intersection(other)
        let overlap =
          area.width * area.height / min(frame.width * frame.height, other.width * other.height)
        return (
          w, other,
          hypot(frame.midX - other.midX, frame.midY - other.midY) + overlap * screen.frame.width
        )
      }
      guard let (other, rect, _) = candidates.min(by: { $0.2 < $1.2 }) else {
        NSSound.beep()
        return
      }
      record([(window, frame), (other, rect)])
      remember(window, frame)
      remember(other, rect)
      let bounds = convert(screen.visibleFrame)
      other.move(frame, within: bounds)
      window.move(rect, within: bounds)
    case .undo: undoArrangement()
    case .focusMode: focus(window, screen, frame)
    case .zone1, .zone2, .zone3:
      let b = convert(screen.visibleFrame)
      let zone = savedZones()[action.rawValue - Action.zone1.rawValue]
      remember(window, frame)
      record([(window, frame)])
      window.move(spaced(zone.frame(in: b), in: b, gap: gap), within: b)
    }
  }

  func target(_ tile: Tile, _ screen: NSScreen, _ frame: CGRect) -> CGRect? {
    let bounds = convert(screen.visibleFrame)
    if tile == .center {
      return CGRect(
        x: floor(bounds.midX - frame.width / 2), y: floor(bounds.midY - frame.height / 2),
        width: frame.width, height: frame.height)
    }
    guard let rect = tile.frame(in: screen.visibleFrame) else { return nil }
    return convert(spaced(rect, in: screen.visibleFrame, gap: gap))
  }
  func hover(_ tile: Tile, active: Bool) {
    if !active {
      if hovering == tile { hideHover() }
      return
    }
    guard !UserDefaults.standard.bool(forKey: "disableHover"), let window = captured,
      let frame = window.frame,
      let screen = screenFor(frame), let rect = target(tile, screen, frame)
    else {
      hideHover()
      return
    }
    hovering = tile
    previewStyle()
    preview.setFrame(convert(rect), display: true)
    if let host = column.isShown ? column.contentViewController?.view.window : panel {
      preview.order(.below, relativeTo: host.windowNumber)
    }
  }
  func hideHover() {
    if hovering != nil {
      preview.orderOut(nil)
      hovering = nil
    }
  }
}
