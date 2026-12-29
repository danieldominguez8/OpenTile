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
    if !pendingSizeRestores.isEmpty {
      for (window, _) in group { if let pid = window.process { pendingSizeRestores[pid] = nil } }
    }
    undoStack.append(group)
    if undoStack.count > 30 { undoStack.removeFirst() }
  }
  func undoArrangement() {
    cancelDrag()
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
      let moved = transferred(frame, from: convert(screen.visibleFrame), to: dest)
      window.move(moved, within: dest)
      trackPlacement(window, requested: moved)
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
      trackPlacement(other, requested: frame)
      trackPlacement(window, requested: rect)
    case .undo: undoArrangement()
    case .focusMode: focus(window, screen, frame)
    case .zone1, .zone2, .zone3:
      let zone = DragDestination.zone(action.rawValue - Action.zone1.rawValue + 1)
      if let rect = zone.frame(
        in: convert(screen.visibleFrame), original: frame, zones: savedZones(), gap: gap)
      {
        commitPlacement(rect, on: screen, window: window, original: frame, feedback: false)
      }
    }
  }

  func target(_ tile: Tile, _ screen: NSScreen, _ frame: CGRect) -> CGRect? {
    DragDestination.tile(tile).frame(
      in: convert(screen.visibleFrame), original: frame, zones: [], gap: gap)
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
