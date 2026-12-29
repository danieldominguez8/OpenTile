import Cocoa
import Layout

/// The preview and the released window share a single AX frame and display.
struct DragPlacement: Equatable {
  let destination: DragDestination?
  let screen: NSScreen
  let frame: CGRect
}

extension Controller {
  static let dragRegionsKey = "dragRegions.v2"

  static func dragMoved(from start: CGPoint, to point: CGPoint) -> Bool {
    hypot(point.x - start.x, point.y - start.y) > 5
  }

  func isFocused(_ window: Window) -> Bool {
    guard let focused = focusedDragWindow() else { return false }
    return CFEqual(window.element, focused.element)
  }

  func saveDragRegions(_ regions: DragRegions) {
    guard regions != dragRegions else { return }
    cancelDrag()
    dragRegions = regions
    dragPreferences.set(regions.raw, forKey: Self.dragRegionsKey)
  }

  func cancelDrag(keepRefit: Bool = false) {
    if !keepRefit { shiftRefit = nil }
    shiftSession?.stop()
    shiftSession = nil
    lastShiftMotion = nil
    shiftReleasePoint = nil
    trackingDrag = false
    remainingDragChecks = 0
    timer?.invalidate()
    timer = nil
    hidePalette()
    if pending != nil { preview.orderOut(nil) }
    drag = nil
    pending = nil
    neighborSnapshot=nil
    dragZones = nil
  }

  func dragChoice(_ point: CGPoint, _ screen: NSScreen, shift: Bool, releasing: Bool = false)
    -> DragDestination?
  {
    if shiftMode == .palette && shift {
      if palettePanel?.screen != screen { hidePalette() }
      guard !releasing || palettePanel != nil else { return nil }
      // An unselected Shift palette must not accidentally trigger an edge.
      return paletteChoice(point, screen: screen).map(DragDestination.tile)
    }
    hidePalette()
    return dragRegions.hit(at: point, in: screen.frame)
  }

  func dragPlacement(at point: CGPoint, original: CGRect, shift: Bool, releasing: Bool = false)
    -> DragPlacement?
  {
    let screens = NSScreen.screens
    guard let index = DragRegions.display(at: point, in: screens.map(\.frame)) else {
      hidePalette()
      return nil
    }
    let screen = screens[index]
    guard let destination = dragChoice(point, screen, shift: shift, releasing: releasing) else {
      return nil
    }
    if case .zone = destination, dragZones == nil { dragZones = savedZones(from: dragPreferences) }
    guard
      let rect = destination.frame(
        in: convert(screen.visibleFrame), original: original, zones: dragZones ?? [], gap: gap)
    else { return nil }
    return DragPlacement(destination: destination, screen: screen, frame: rect)
  }

  func updateDrag(
    _ window: Window, _ start: CGRect, _ mouse: CGPoint, _ point: CGPoint,
    shift: Bool = NSEvent.modifierFlags.contains(.shift)
  ) {
    guard let current = window.frame else {
      cancelDrag()
      return
    }
    if handleShiftDrag(
      window, start: start, current: current, mouse: mouse, point: point, held: shift,
      releasing: false)
    {
      return
    }
    let previous = pending
    pending = resolveDrag(
      start: start, mouse: mouse, point: point, current: current,
      shift: shift, releasing: false)
    guard let pending else {
      if previous != nil { preview.orderOut(nil) }
      return
    }
    if pending != previous {
      previewStyle()
      preview.setFrame(convert(pending.frame), display: true)
      preview.orderFrontRegardless()
    }
  }

  private func resolveDrag(
    start: CGRect, mouse: CGPoint, point: CGPoint, current: CGRect, shift: Bool, releasing: Bool
  ) -> DragPlacement? {
    if !arrangingApps.isEmpty, current != start { interruptComposition() }
    guard toggle.state == .on, current.size == start.size,
      Self.dragMoved(from: start.origin, to: current.origin),
      abs(current.minX - start.minX - point.x + mouse.x) < 20
    else {
      hidePalette()
      return nil
    }
    return dragPlacement(at: point, original: start, shift: shift, releasing: releasing)
      ?? alignNeighbor(current:current,point:point,shift:shift,releasing:releasing)
  }

  func screenPoint(of event: NSEvent) -> CGPoint {
    event.cgEvent?.unflippedLocation ?? event.window?.convertPoint(
      toScreen: event.locationInWindow) ?? event.locationInWindow
  }

  // A final mouse-up can land between preview ticks. Use the event's own
  // location and modifiers without drawing a new overlay while committing.
  func finishDrag(_ event: NSEvent) {
    finishDrag(at: screenPoint(of: event), shift: event.modifierFlags.contains(.shift))
  }

  func finishDrag(at point: CGPoint, shift: Bool) {
    defer { cancelDrag(keepRefit: true) }
    guard let (window, original, mouse) = drag, let current = window.frame else { return }
    if current != original {
      guard isFocused(window) else { return }
      interruptComposition()
    }
    if handleShiftDrag(
      window, start: original, current: current, mouse: mouse, point: point, held: shift,
      releasing: true)
    {
      return
    }
    guard
      let placement = resolveDrag(
        start: original, mouse: mouse, point: point, current: current, shift: shift, releasing: true
      )
    else {
      resizeNeighbors(window, original)
      return
    }
    guard NSScreen.screens.contains(placement.screen) else { return }
    assistTask?.cancel()
    lastCycle = nil
    cycleStep = 0
    commitPlacement(placement.frame, on: placement.screen, window: window, original: original)
    if case .tile(let tile) = placement.destination {
      scheduleAssist(tile, window: window, screen: placement.screen, cycling: false)
    }
  }
}
