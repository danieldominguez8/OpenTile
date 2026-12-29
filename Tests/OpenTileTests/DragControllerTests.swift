import AppKit
import Layout
import XCTest

@testable import OpenTile

final class DragControllerTests: XCTestCase {
  @MainActor func testUpgradeAndResetDoNotBringBackCornerReach() async throws {
    _ = NSApplication.shared
    let suite = "OpenTileUpgrade." + UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let old =
      #"{"bottomLeft":{"action":"bottom-left","size":192},"topLeft":{"action":"top-left","size":72},"topRight":{"action":"zone2","size":90},"bottom":{"action":"bottom","size":11},"right":{"action":"off","size":13}}"#
    store.set(old, forKey: "dragRegions.v1")
    let c = Controller(dragPreferences: store)
    XCTAssertNil(store.object(forKey: "dragRegions.v2"))
    XCTAssertEqual(c.dragRegions[.bottomLeft], .tile(.west))
    XCTAssertEqual(c.dragRegions[.bottom], .tile(.centerColumn))
    XCTAssertEqual(c.dragRegions[.topLeft], .tile(.wideLeft))
    XCTAssertEqual(c.dragRegions[.topRight], .zone(2))
    XCTAssertEqual(c.dragRegions[.right], .off)
    XCTAssertEqual(c.dragRegions.depth(for: .right), 13)
    XCTAssertEqual(c.dragRegions.depth(for: .topLeft), 6)
    for segment in [DragRegion.bottomLeft, .bottom, .bottomRight] {
      XCTAssertEqual(c.dragRegions.depth(for: segment), 11)
    }
    c.saveDragRegions(DragRegions())
    XCTAssertEqual(store.string(forKey: "dragRegions.v2"), "{}")
    XCTAssertEqual(store.string(forKey: "dragRegions.v1"), old)
    XCTAssertEqual(Controller(dragPreferences: store).dragRegions, DragRegions())
    store.set(["wrong": "type"], forKey: "dragRegions.v2")
    XCTAssertEqual(Controller(dragPreferences: store).dragRegions, DragRegions())
  }

  @MainActor func testPlacementMatchesManualTileAndZone() async throws {
    _ = NSApplication.shared
    guard let screen = NSScreen.screens.first else { throw XCTSkip("Requires a display") }
    let c = Controller()
    let bounds = convert(screen.visibleFrame)
    let initial = bounds.insetBy(dx: bounds.width / 3, dy: bounds.height / 3)
    let edge = CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY)
    let bottomLeft = CGPoint(
      x: screen.frame.minX + screen.frame.width / 4, y: screen.frame.minY + 1)
    c.dragRegions = DragRegions()
    let left = c.dragPlacement(at: edge, original: initial, shift: false)
    let third = c.dragPlacement(at: bottomLeft, original: initial, shift: false)
    XCTAssertEqual(left?.destination, .tile(.left))
    XCTAssertEqual(left?.frame, c.target(.left, screen, initial))
    XCTAssertEqual(third?.destination, .tile(.west))
    XCTAssertEqual(third?.frame, c.target(.west, screen, initial))
    c.dragRegions[.bottomLeft] = .off
    XCTAssertNil(c.dragPlacement(at: bottomLeft, original: initial, shift: false))
    c.dragRegions[.bottomLeft] = .zone(2)
    c.dragZones = Zone.starter
    let zone = c.dragPlacement(at: bottomLeft, original: initial, shift: false)
    XCTAssertEqual(zone?.frame, spaced(Zone.starter[1].frame(in: bounds), in: bounds, gap: c.gap))
  }

  @MainActor func testCancellationDropsPendingSnapAndTimers() async throws {
    _ = NSApplication.shared
    guard let screen = NSScreen.screens.first else { throw XCTSkip("Requires a display") }
    let c = Controller()
    let timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: false) { _ in
      XCTFail("stale drag timer")
    }
    c.timer = timer
    c.pending = DragPlacement(
      destination: .tile(.left), screen: screen, frame: convert(screen.visibleFrame))
    c.dragZones = Zone.starter
    c.cancelDrag()
    XCTAssertFalse(timer.isValid)
    XCTAssertNil(c.timer)
    XCTAssertNil(c.pending)
    XCTAssertNil(c.dragZones)
    XCTAssertFalse(c.preview.isVisible)
  }

  @MainActor func testDisplayChangeBlocksFurtherDragEventsUntilNextMouseDown() async throws {
    _ = NSApplication.shared
    let c = Controller()
    defer {
      NSObject.cancelPreviousPerformRequests(withTarget: c)
      c.cancelDrag()
    }
    func send(_ type: NSEvent.EventType) throws {
      let event = try XCTUnwrap(
        NSEvent.mouseEvent(
          with: type, location: .zero, modifierFlags: [], timestamp: 0,
          windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 0))
      c.handleDragEvent(event)
    }

    try send(.leftMouseDown)
    try send(.leftMouseDragged)
    let first = try XCTUnwrap(c.timer)
    c.displaysChanged()
    XCTAssertFalse(first.isValid)
    try send(.leftMouseDragged)
    XCTAssertNil(c.timer, "A cancelled drag must not start looking for a new window")
    try send(.leftMouseUp)
    XCTAssertTrue(c.undoStack.isEmpty)
    try send(.leftMouseDown)
    try send(.leftMouseDragged)
    XCTAssertEqual(c.timer?.isValid, true)
    try send(.leftMouseUp)
    XCTAssertNil(c.timer)
  }
}

extension DragControllerTests {
  @MainActor func testControllerPersistenceAndShiftOverride() async throws {
    _ = NSApplication.shared
    guard let screen = NSScreen.screens.first else { throw XCTSkip("Requires a display") }
    let suite = "OpenTileDragTests." + UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let c = Controller(dragPreferences: store)
    defer { c.cancelDrag() }
    let bottomLeft = CGPoint(
      x: screen.frame.minX + screen.frame.width / 4, y: screen.frame.minY + 1)
    let bounds = convert(screen.visibleFrame)
    var rules = DragRegions()
    rules[.bottomLeft] = .zone(3)
    rules.setDepth(17, for: .bottomLeft)
    c.saveDragRegions(rules)
    let next = Controller(dragPreferences: store)
    XCTAssertEqual(next.dragRegions, rules)
    store.set(try JSONEncoder().encode(Zone.starter), forKey: "zones")
    let chosen = c.dragPlacement(at: bottomLeft, original: bounds, shift: false)
    XCTAssertEqual(chosen?.frame, spaced(Zone.starter[2].frame(in: bounds), in: bounds, gap: c.gap))
    XCTAssertEqual(c.dragZones, Zone.starter)
    c.pending = chosen
    c.setDragEnabled(false)
    XCTAssertTrue(store.bool(forKey: "disableDrag"))
    XCTAssertEqual(c.toggle.state, .off)
    XCTAssertNil(c.pending)
    XCTAssertNil(c.dragZones)
    XCTAssertEqual(c.dragRegions, rules)
    c.setDragEnabled(true)
    defer { c.setDragEnabled(false) }
    XCTAssertFalse(store.bool(forKey: "disableDrag"))
    XCTAssertEqual(c.toggle.state, .on)
    store.set(true, forKey: "snapPalette")
    XCTAssertNil(c.dragChoice(bottomLeft, screen, shift: true))
    let hit = try XCTUnwrap(c.paletteRects.first)
    XCTAssertEqual(
      c.dragChoice(CGPoint(x: hit.midX, y: hit.midY), screen, shift: true),
      c.paletteTiles.first.map(DragDestination.tile))
    XCTAssertEqual(c.dragChoice(bottomLeft, screen, shift: false), .zone(3))
    XCTAssertNil(c.palettePanel)
  }
}

extension DragControllerTests {
  @MainActor func withDisposableWindow(_ exercise: (Window, NSScreen, CGRect) throws -> Void)
    async throws
  {
    guard let path = ProcessInfo.processInfo.environment["OPENTILE_DRAG_FIXTURE"] else {
      throw XCTSkip("Run scripts/test-drag-regions for the live test")
    }
    _ = NSApplication.shared
    let screen = try XCTUnwrap(NSScreen.screens.first)
    let fixture = Process()
    fixture.executableURL = URL(fileURLWithPath: path)
    try fixture.run()
    defer { if fixture.isRunning { fixture.terminate() } }
    let ax = AXUIElementCreateApplication(fixture.processIdentifier)
    var value: CFTypeRef?
    for _ in 0..<50 {
      try await Task.sleep(nanoseconds: 100_000_000)
      if AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &value) == .success,
        let list = value as? [AXUIElement], !list.isEmpty
      {
        break
      }
    }
    let w = Window(element: try XCTUnwrap((value as? [AXUIElement])?.first))
    let original = try XCTUnwrap(w.frame)
    try exercise(w, screen, original)
  }

  /// Run scripts/test-drag-regions to exercise window control from an authorized terminal.
  @MainActor func testDragReleaseWithDisposableWindow() async throws {
    try await withDisposableWindow(verifyDragRelease)
  }

  @MainActor private func verifyDragRelease(w: Window, screen: NSScreen, original: CGRect) throws {
    let start = convert(original)
    let mouse = CGPoint(x: start.minX + 10, y: start.maxY - 10)
    let side = CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY)
    let bottomLeft = CGPoint(x: side.x, y: screen.frame.minY + 1)
    let suite = "OpenTileDragTests." + UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let c = Controller(dragPreferences: store)
    c.toggle.state = .on
    c.focusedDragWindow = { w }
    c.dragRegions = DragRegions()
    c.preview.ignoresMouseEvents = true
    defer { c.cancelDrag() }
    let moved = original.offsetBy(dx: side.x - mouse.x, dy: 0)
    func release(at point: CGPoint, shift: Bool = false) throws {
      let event = try XCTUnwrap(
        NSEvent.mouseEvent(
          with: .leftMouseUp, location: point, modifierFlags: shift ? .shift : [], timestamp: 0,
          windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 0))
      c.handleDragEvent(event)
    }
    func startDrag() {
      c.drag = (w, original, mouse)
      w.move(moved)
      c.updateDrag(w, original, mouse, side)
    }
    // Hit the interior of each third, well away from the ends of the display.
    for (fraction, upper, lower) in [
      (CGFloat(0.25), Tile.wideLeft, Tile.west), (0.5, .fill, .centerColumn),
      (0.75, .wideRight, .east),
    ] {
      let x = screen.frame.minX + screen.frame.width * fraction
      for (y, tile) in [(screen.frame.maxY - 1, upper), (screen.frame.minY + 1, lower)] {
        let point = CGPoint(x: x, y: y)
        c.drag = (w, original, mouse)
        w.move(original.offsetBy(dx: x - mouse.x, dy: 35))
        c.updateDrag(w, original, mouse, point)
        let expected = try XCTUnwrap(c.target(tile, screen, original))
        XCTAssertEqual(c.pending?.destination, .tile(tile))
        XCTAssertTrue(c.preview.isVisible)
        XCTAssertEqual(convert(c.preview.frame), expected)
        try release(at: point)
        XCTAssertEqual(w.frame, expected)
        XCTAssertFalse(c.preview.isVisible)
        c.undoArrangement()
        XCTAssertEqual(w.frame, original)
      }
    }
    startDrag()
    XCTAssertEqual(c.pending?.destination, .tile(.left))
    XCTAssertTrue(c.preview.isVisible)
    // The last event crosses into another region before the next preview tick.
    try release(at: bottomLeft)
    XCTAssertEqual(w.frame, c.target(.west, screen, original))
    XCTAssertFalse(c.preview.isVisible)
    c.undoArrangement()
    XCTAssertEqual(w.frame, original)
    c.dragRegions[.bottomLeft] = .off
    startDrag()
    try release(at: bottomLeft)
    XCTAssertEqual(w.frame, moved)
    XCTAssertTrue(c.undoStack.isEmpty)
    c.dragRegions[.left] = .zone(2)
    startDrag()
    let expected = try XCTUnwrap(c.pending?.frame)
    XCTAssertEqual(convert(c.preview.frame), expected)
    try release(at: side)
    XCTAssertEqual(w.frame, expected)
    c.undoArrangement()
    XCTAssertEqual(w.frame, original)
    c.dragRegions[.left] = .tile(.left)
    // A Shift drop in the interior of the display must not require edge contact.
    let topLeft = CGPoint(
      x: screen.visibleFrame.minX + screen.visibleFrame.width * 0.25,
      y: screen.visibleFrame.maxY - screen.visibleFrame.height * 0.25)
    c.drag = (w, original, mouse)
    w.move(original.offsetBy(dx: topLeft.x - mouse.x, dy: mouse.y - topLeft.y))
    try release(at: topLeft, shift: true)
    XCTAssertEqual(w.frame, c.target(.nw, screen, original))
    c.undoArrangement()
    XCTAssertEqual(w.frame, original)
    store.set(true, forKey: "snapPalette")
    startDrag()
    try release(at: side, shift: true)
    XCTAssertEqual(w.frame, moved)
    XCTAssertTrue(c.undoStack.isEmpty)
    XCTAssertFalse(c.preview.isVisible)
    XCTAssertNil(c.palettePanel)
    startDrag()
    c.toggle.state = .off
    try release(at: side)
    XCTAssertEqual(w.frame, moved)
    XCTAssertTrue(c.undoStack.isEmpty)
    print("Verified drag placement and undo")
  }
}
