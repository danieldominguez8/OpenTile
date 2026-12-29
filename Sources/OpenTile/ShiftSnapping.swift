import AppKit
import Layout
import SwiftUI

enum ShiftMode: String, CaseIterable {
  case regions, palette, off

  var title: String {
    switch self {
    case .regions: return tr("Show regions")
    case .palette: return tr("Floating palette")
    case .off: return tr("Off")
    }
  }
}

struct ShiftTarget: Equatable {
  let screen: NSScreen
  let index: Int
  let frame: CGRect
}

/// One session belongs to a single window move. A locked target survives
/// further pointer motion until macOS ends its native title-bar drag.
final class ShiftSession {
  enum Phase {
    case watching
    case choosing(ShiftTarget?)
    case committed(ShiftTarget)
  }

  var phase: Phase = .watching
  var panel: NSPanel?
  var monitor: Any?
  var timer: Timer?
  var lostButtonAt: TimeInterval?
  var lastFocusCheck: TimeInterval = 0

  var choosing: Bool {
    if case .choosing = phase { return true }
    return false
  }

  var locked: ShiftTarget? {
    if case .committed(let target) = phase { return target }
    return nil
  }

  func show(_ target: ShiftTarget?, layout: ShiftLayout, gap: CGFloat) {
    if case .choosing(let previous) = phase, previous == target, panel?.isVisible == true { return }
    phase = .choosing(target)
    guard let target else {
      hide()
      return
    }
    let bounds = target.screen.visibleFrame
    let pane =
      panel
      ?? NSPanel(
        contentRect: bounds, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
    if panel == nil {
      pane.ignoresMouseEvents = true
      pane.hasShadow = false
      pane.isOpaque = false
      pane.backgroundColor = .clear
      pane.level = .statusBar
      pane.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
      pane.animationBehavior = .none
      panel = pane
    }
    let content = ShiftOverlay(layout: layout, active: target.index, gap: gap)
    if let view = pane.contentView as? NSHostingView<ShiftOverlay> {
      view.rootView = content
    } else {
      pane.contentView = NSHostingView(rootView: content)
    }
    pane.setFrame(bounds, display: true)
    pane.orderFrontRegardless()
  }

  func hide() {
    panel?.orderOut(nil)
    panel = nil
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    if let monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
    hide()
    phase = .watching
  }

  deinit { stop() }
}

extension Controller {
  static let shiftLayoutKey = "shiftLayout.v1"
  static let shiftModeKey = "shiftDragMode"

  var shiftMode: ShiftMode {
    if let name = dragPreferences.string(forKey: Self.shiftModeKey),
      let mode = ShiftMode(rawValue: name)
    {
      return mode
    }
    return dragPreferences.bool(forKey: "snapPalette") ? .palette : .regions
  }

  func saveShiftMode(_ mode: ShiftMode) {
    guard mode != shiftMode else { return }
    cancelDrag()
    dragPreferences.set(mode.rawValue, forKey: Self.shiftModeKey)
  }

  func saveShiftLayout(_ layout: ShiftLayout) {
    guard layout != shiftLayout else { return }
    cancelDrag()
    shiftLayout = layout
    dragPreferences.set(layout.data, forKey: Self.shiftLayoutKey)
  }

  func shiftTarget(at point: CGPoint) -> ShiftTarget? {
    let screens = NSScreen.screens
    guard let display = DragRegions.display(at: point, in: screens.map(\.frame)) else { return nil }
    let screen = screens[display]
    let visible = screen.visibleFrame
    guard let index = shiftLayout.index(at: point, in: visible) else { return nil }
    let frame = shiftLayout.frames(in: convert(visible), gap: gap)[index]
    guard !frame.isEmpty else { return nil }
    return ShiftTarget(screen: screen, index: index, frame: frame)
  }

  // Observe only modifier transitions on an actual window move. The timer
  // also catches a stationary release if a flags event is missed.
  private func watchShift() -> ShiftSession {
    if let session = shiftSession { return session }
    let session = ShiftSession()
    shiftSession = session
    session.monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) {
      [weak self, weak session] event in
      guard let self, let session else { return }
      self.handleShiftFlags(event, session: session)
    }
    let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self, weak session] timer in
      guard let self, let session, self.shiftSession === session else {
        timer.invalidate()
        return
      }
      let input = self.readDragInput()
      self.sampleShift(session, held: input.shift, down: input.down, point: input.point)
    }
    session.timer = timer
    RunLoop.main.add(timer, forMode: .common)
    return session
  }

  func handleShiftFlags(_ event: NSEvent, session: ShiftSession) {
    guard shiftSession === session, session.locked == nil else { return }
    let input = readDragInput()
    let held = event.modifierFlags.contains(.shift)
    // The physical pointer can already be somewhere else by the time this
    // event arrives. Preserve the release even if mouse-up is already queued.
    if !held, session.choosing || lastShiftMotion != nil, shiftReleasePoint == nil {
      shiftReleasePoint = event.cgEvent?.unflippedLocation ?? lastShiftMotion ?? input.point
    }
    sampleShift(session, held: held, down: input.down, point: input.point)
  }

  func sampleShift(
    _ session: ShiftSession, held: Bool, down: Bool = NSEvent.pressedMouseButtons & 1 != 0,
    point: CGPoint = NSEvent.mouseLocation, now: TimeInterval = ProcessInfo.processInfo.systemUptime
  ) {
    guard shiftSession === session else { return }
    guard let (window, start, mouse) = drag, toggle.state == .on, pointerEdit == nil else {
      cancelDrag()
      return
    }
    guard down else {
      // Mouse-up is delivered asynchronously. Allow it to use its own location
      // before abandoning a gesture whose button event never arrives.
      session.hide()
      if let lost = session.lostButtonAt {
        if now - lost >= 0.12 { cancelDrag() }
      } else {
        session.lostButtonAt = now
      }
      return
    }
    if session.lostButtonAt != nil {
      cancelDrag()
      return
    }
    if now - session.lastFocusCheck >= 0.2 {
      session.lastFocusCheck = now
      guard isFocused(window) else {
        cancelDrag()
        return
      }
    }
    guard session.locked == nil, held != session.choosing || shiftReleasePoint != nil else {
      return
    }
    updateDrag(window, start, mouse, point, shift: held)
  }

  /// A click, text drag or resize must not arm a screen-wide target. Require
  /// actual window movement that follows the pointer, allowing vertical stops
  /// imposed by the Dock or menu bar.
  private func isWindowMove(
    start: CGRect, current: CGRect, mouse: CGPoint, point: CGPoint
  ) -> Bool {
    let dx = current.minX - start.minX
    let dy = current.minY - start.minY
    guard current.size == start.size, Self.dragMoved(from: start.origin, to: current.origin),
      Self.dragMoved(from: mouse, to: point),
      abs(dx - (point.x - mouse.x)) < 20
    else { return false }
    if abs(dy + point.y - mouse.y) < 20 { return true }
    let top = convert(current).maxY
    return NSScreen.screens.contains { screen in
      let visible = screen.visibleFrame
      guard point.x >= screen.frame.minX, point.x <= screen.frame.maxX else { return false }
      return (point.y >= visible.maxY - 20 && abs(top - visible.maxY) < 20)
        || (point.y <= visible.minY + 20 && abs(top - visible.minY) < 100)
    }
  }

  /// True consumes this update, including a release. A committed gesture must
  /// never pass through to an ordinary edge or linked resize.
  func handleShiftDrag(
    _ window: Window, start: CGRect, current: CGRect, mouse: CGPoint,
    point: CGPoint, held: Bool, releasing: Bool
  ) -> Bool {
    guard toggle.state == .on, pointerEdit == nil, shiftMode == .regions else {
      if shiftSession != nil {
        cancelDrag()
        return true
      }
      return false
    }
    if let locked = shiftSession?.locked {
      if releasing, current != locked.frame, NSScreen.screens.contains(locked.screen),
        isFocused(window)
      {
        // macOS can keep moving the window until the physical mouse-up.
        // Refit silently without recording a second Undo or playing a sound.
        window.move(
          locked.frame, within: convert(locked.screen.visibleFrame), silent: true,
          refit: shiftRefitGuard())
        trackPlacement(window,requested:locked.frame)
      }
      return true
    }
    let choosing = shiftSession?.choosing == true
    // If Shift was released before we could observe modifiers, the last
    // Shift-drag event is our best available location for that release.
    let release = shiftReleasePoint ?? (held ? nil : lastShiftMotion)
    let usesRegions = held || release != nil
    guard current.size == start.size else {
      if choosing {
        cancelDrag()
        return true
      }
      return false
    }
    if !choosing {
      let followsPointer = isWindowMove(start: start, current: current, mouse: mouse, point: point)
      let followsRelease =
        release.map {
          isWindowMove(start: start, current: current, mouse: mouse, point: $0)
        } ?? false
      guard followsPointer || followsRelease else {
        if usesRegions { clearEdgePreview() }
        return usesRegions
      }
      if !usesRegions {
        if !releasing && trackingDrag && shiftSession == nil { _ = watchShift() }
        return false
      }
    }
    guard isFocused(window) else {
      cancelDrag()
      return true
    }
    if !arrangingApps.isEmpty { interruptComposition() }
    clearEdgePreview()
    let target = shiftTarget(at: release ?? point)
    if held && !releasing && release == nil {
      watchShift().show(target, layout: shiftLayout, gap: gap)
      return true
    }
    guard let target else {
      cancelDrag()
      return true
    }
    shiftSession?.hide()
    if !releasing { watchShift().phase = .committed(target) }
    timer?.invalidate()
    timer = nil
    assistTask?.cancel()
    lastCycle = nil
    cycleStep = 0
    commitPlacement(
      target.frame, on: target.screen, window: window, original: start,
      refit: releasing ? shiftRefitGuard() : { false })
    return true
  }

  private func clearEdgePreview() {
    if pending != nil {
      preview.orderOut(nil)
      pending = nil
    }
    if palettePanel != nil { hidePalette() }
  }

  private func shiftRefitGuard() -> () -> Bool {
    let id = UUID()
    shiftRefit = id
    return { [weak self] in self?.shiftRefit == id }
  }
}
