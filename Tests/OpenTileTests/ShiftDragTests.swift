import AppKit
import Layout
import XCTest

@testable import OpenTile

extension DragControllerTests {
  @MainActor func testShiftSettingsAndPaletteMigration() async throws {
    _ = NSApplication.shared
    let suite = "OpenTileShiftTests." + UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let controller = Controller(dragPreferences: store)
    XCTAssertEqual(controller.shiftMode, .regions)
    XCTAssertEqual(controller.shiftLayout, ShiftLayout())
    store.set(true, forKey: "snapPalette")
    XCTAssertEqual(controller.shiftMode, .palette)
    controller.saveShiftMode(.regions)
    var layout = ShiftLayout(.sixths)
    layout.move(.horizontal, to: 0.7)
    controller.saveShiftLayout(layout)
    let next = Controller(dragPreferences: store)
    XCTAssertEqual(next.shiftMode, .regions)
    XCTAssertEqual(next.shiftLayout, layout)
    next.saveShiftMode(.off)
    XCTAssertEqual(Controller(dragPreferences: store).shiftMode, .off)
    XCTAssertNil(store.object(forKey: Controller.dragRegionsKey))
    XCTAssertNil(store.object(forKey: "zones"))
    XCTAssertTrue(store.bool(forKey: "snapPalette"))
  }

  @MainActor func testShiftReleaseWithDisposableWindow() async throws {
    try await withDisposableWindow { w, screen, original in
      let suite = "OpenTileShiftWindow." + UUID().uuidString
      let store = try XCTUnwrap(UserDefaults(suiteName: suite))
      defer { store.removePersistentDomain(forName: suite) }
      let c = Controller(dragPreferences: store)
      c.toggle.state = .on
      c.focusedDragWindow = { w }
      c.preview.ignoresMouseEvents = true
      defer { c.cancelDrag() }
      let first = convert(original)
      let mouse = CGPoint(x: first.minX + 30, y: first.maxY - 12)
      let visible = screen.visibleFrame
      func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: visible.minX + x * visible.width, y: visible.maxY - y * visible.height)
      }
      func begin(_ p: CGPoint, shift: Bool = false) throws -> ShiftSession {
        c.cancelDrag()
        c.trackingDrag = true
        c.drag = (w, original, mouse)
        w.move(original.offsetBy(dx: p.x - mouse.x, dy: mouse.y - p.y))
        c.updateDrag(w, original, mouse, p, shift: shift)
        return try XCTUnwrap(c.shiftSession)
      }
      func release(_ p: CGPoint, shift: Bool) throws {
        let event = try XCTUnwrap(
          NSEvent.mouseEvent(
            with: .leftMouseUp, location: p,
            modifierFlags: shift ? .shift : [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 2, clickCount: 1, pressure: 0))
        c.handleDragEvent(event)
      }
      for (i, tile) in [Tile.nw, .ne, .sw, .se].enumerated() {
        let p = point(i % 2 == 0 ? 0.25 : 0.75, i < 2 ? 0.25 : 0.75)
        let session = try begin(p)
        XCTAssertNil(session.panel)
        c.sampleShift(session, held: true, down: true, point: p)
        let panel = try XCTUnwrap(session.panel)
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(panel.ignoresMouseEvents)
        XCTAssertFalse(panel.isKeyWindow)
        XCTAssertEqual(panel.frame, visible)
        XCTAssertFalse(c.preview.isVisible)
        XCTAssertTrue(c.undoStack.isEmpty)
        let expected = try XCTUnwrap(c.target(tile, screen, original))
        XCTAssertEqual(c.shiftTarget(at: p)?.frame, expected)
        // No more motion events. Releasing the modifier alone must place the window.
        c.sampleShift(session, held: false, down: true, point: p)
        XCTAssertEqual(w.frame, expected)
        XCTAssertEqual(session.locked?.index, i)
        XCTAssertFalse(panel.isVisible)
        XCTAssertEqual(c.undoStack.count, 1)
        // Simulate macOS continuing a drag before the button finally goes up.
        w.move(expected.offsetBy(dx: 18, dy: 8))
        let edge = CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY)
        c.sampleShift(session, held: true, down: true, point: edge)
        try release(edge, shift: false)
        XCTAssertEqual(w.frame, expected)
        XCTAssertEqual(c.undoStack.count, 1)
        XCTAssertNil(c.shiftSession)
        XCTAssertNil(session.timer)
        XCTAssertNil(session.monitor)
        XCTAssertNil(c.pending)
        c.undoArrangement()
        XCTAssertEqual(w.frame, original)
      }

      let p = point(0.7, 0.2)
      // Undo is a new intent. Mouse-up must not silently reapply the lock.
      let untilUndo = try begin(p, shift: true)
      c.sampleShift(untilUndo, held: false, down: true, point: p)
      XCTAssertEqual(c.undoStack.count, 1)
      c.undoArrangement()
      XCTAssertEqual(w.frame, original)
      try release(p, shift: false)
      XCTAssertEqual(w.frame, original)
      XCTAssertTrue(c.undoStack.isEmpty)

      var custom = ShiftLayout(.mainLeft)
      custom.move(.vertical, to: 0.6)
      c.saveShiftLayout(custom)
      let active = try begin(p, shift: true)
      XCTAssertTrue(active.choosing)
      let finalPoint = point(0.3, 0.85)
      let expected = try XCTUnwrap(c.shiftTarget(at: finalPoint))
      try release(finalPoint, shift: true)
      XCTAssertEqual(w.frame, expected.frame)
      XCTAssertNil(c.shiftSession)
      c.sampleShift(active, held: false, down: true, point: p)
      XCTAssertEqual(c.undoStack.count, 1)
      c.undoArrangement()
      XCTAssertEqual(w.frame, original)

      // The flags event can be missing when a mouse-up without Shift arrives.
      let choosing = try begin(p, shift: true)
      let target = try XCTUnwrap(c.shiftTarget(at: p))
      c.sampleShift(choosing, held: false, down: false, point: p, now: 1)
      try release(p, shift: false)
      XCTAssertEqual(w.frame, target.frame)
      XCTAssertEqual(c.undoStack.count, 1)
      c.undoArrangement()
      XCTAssertEqual(w.frame, original)

      let missed = try begin(p, shift: true)
      c.sampleShift(missed, held: false, down: false, point: p, now: 1)
      c.sampleShift(missed, held: false, down: false, point: p, now: 1.3)
      XCTAssertNil(c.shiftSession)
      XCTAssertNil(missed.panel)
      XCTAssertFalse(c.trackingDrag)
      XCTAssertTrue(c.undoStack.isEmpty)

      let cancelled = try begin(p, shift: true)
      c.saveShiftLayout(ShiftLayout())
      XCTAssertNil(cancelled.panel)
      XCTAssertNil(cancelled.timer)
      let fresh = try begin(p, shift: true)
      c.sampleShift(cancelled, held: false, down: true, point: p)
      XCTAssertTrue(c.shiftSession === fresh)
      c.focusedDragWindow = { nil }
      c.sampleShift(fresh, held: false, down: true, point: p)
      XCTAssertNil(c.shiftSession)
      XCTAssertTrue(c.undoStack.isEmpty)
      c.focusedDragWindow = { w }

      c.drag = (w, original, mouse)
      w.move(original)
      c.updateDrag(w, original, mouse, p, shift: true)
      XCTAssertNil(c.shiftSession)
      w.move(original.insetBy(dx: 10, dy: 10))
      c.updateDrag(w, original, mouse, p, shift: true)
      XCTAssertNil(c.shiftSession)
      w.move(original)
      c.pointerEdit = PointerEdit(window: w, start: original, mouse: mouse, resizing: true)
      let moved = original.offsetBy(dx: p.x - mouse.x, dy: mouse.y - p.y)
      w.move(moved)
      c.updateDrag(w, original, mouse, p, shift: true)
      XCTAssertNil(c.shiftSession)
      c.pointerEdit = nil
      c.saveShiftMode(.off)
      c.drag = (w, original, mouse)
      c.updateDrag(w, original, mouse, p, shift: true)
      try release(p, shift: true)
      XCTAssertTrue(c.undoStack.isEmpty)
      XCTAssertNil(c.shiftSession)
      XCTAssertEqual(w.frame, moved)
      print("Verified Shift release and single Undo")
    }
  }

  @MainActor func testDelayedMoveWithDisposableWindow() async throws {
    try await withDisposableWindow { w, screen, original in
      let suite = "OpenTileDelayedMove." + UUID().uuidString
      let store = try XCTUnwrap(UserDefaults(suiteName: suite))
      defer { store.removePersistentDomain(forName: suite) }
      let c = Controller(dragPreferences: store)
      defer { c.cancelDrag() }
      let mouse = CGPoint(x: convert(original).minX + 30, y: convert(original).maxY - 12)
      let point = CGPoint(x: screen.visibleFrame.midX + 40, y: screen.visibleFrame.midY + 40)
      var held = false
      c.readDragInput = { (point, true, held) }
      c.focusedDragWindow = { w }
      c.toggle.state = .on
      c.trackingDrag = true
      c.drag = (w, original, mouse)
      let motion = try XCTUnwrap(
        NSEvent.mouseEvent(
          with: .leftMouseDragged, location: point,
          modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 1,
          clickCount: 1, pressure: 1))
      c.handleDragEvent(motion)
      let first = try XCTUnwrap(c.timer)
      // The pointer has stopped but AX still reports the pre-drag frame.
      first.fire()
      XCTAssertNil(c.shiftSession)
      XCTAssertTrue(c.timer?.isValid == true, "Wait briefly for delayed window motion")
      w.move(original.offsetBy(dx: point.x - mouse.x, dy: mouse.y - point.y))
      c.timer?.fire()
      let session = try XCTUnwrap(c.shiftSession)
      XCTAssertNil(session.panel)
      held = true
      session.timer?.fire()
      XCTAssertTrue(session.choosing)
      held = false
      session.timer?.fire()
      XCTAssertEqual(w.frame, c.target(.ne, screen, original))
      XCTAssertEqual(c.undoStack.count, 1)
      c.finishDrag(at: point, shift: false)
      c.undoArrangement()
      XCTAssertEqual(w.frame, original)

      // Selecting text never moves the window. The retry must be bounded.
      c.trackingDrag = true
      c.drag = (w, original, mouse)
      c.handleDragEvent(motion)
      for _ in 0..<7 { c.timer?.fire() }
      XCTAssertNil(c.timer)
      XCTAssertNil(c.shiftSession)
      XCTAssertEqual(c.remainingDragChecks, 0)
      c.handleDragEvent(motion)
      let stale = try XCTUnwrap(c.timer)
      c.cancelDrag()
      stale.fire()
      XCTAssertFalse(stale.isValid)
      XCTAssertNil(c.timer)
      XCTAssertNil(c.shiftSession)
    }
  }

  @MainActor func testReleaseBeforePollWithDisposableWindow() async throws {
    try await withDisposableWindow { w, screen, original in
      let suite = "OpenTileShiftTiming." + UUID().uuidString
      let store = try XCTUnwrap(UserDefaults(suiteName: suite))
      defer { store.removePersistentDomain(forName: suite) }
      let c = Controller(dragPreferences: store)
      defer { c.cancelDrag() }
      c.focusedDragWindow = { w }
      c.toggle.state = .on
      let mouse = CGPoint(x: convert(original).minX + 25, y: convert(original).maxY - 12)
      let region = CGPoint(x: screen.visibleFrame.midX - 60, y: screen.visibleFrame.midY + 70)
      let edge = CGPoint(x: screen.frame.minX + 1, y: screen.visibleFrame.midY - 80)
      let expected = c.target(.nw, screen, original)
      func start() {
        c.trackingDrag = true
        c.drag = (w, original, mouse)
      }
      func move(to point: CGPoint) {
        w.move(original.offsetBy(dx: point.x - mouse.x, dy: mouse.y - point.y))
      }
      let up = try XCTUnwrap(
        NSEvent.mouseEvent(
          with: .leftMouseUp, location: edge,
          modifierFlags: [], timestamp: 2, windowNumber: 0, context: nil, eventNumber: 3,
          clickCount: 1, pressure: 0))
      let keyUp = try XCTUnwrap(
        NSEvent.keyEvent(
          with: .flagsChanged, location: region,
          modifierFlags: [], timestamp: 1, windowNumber: 0, context: nil, characters: "",
          charactersIgnoringModifiers: "", isARepeat: false, keyCode: 56))
      XCTAssertEqual(keyUp.cgEvent?.unflippedLocation, region)
      for down in [false, true] {
        start()
        move(to: region)
        c.updateDrag(w, original, mouse, region, shift: true)
        let session = try XCTUnwrap(c.shiftSession)
        // The physical pointer has already moved to another region when the key-up arrives.
        c.readDragInput = { (edge, down, false) }
        c.handleShiftFlags(keyUp, session: session)
        if down { XCTAssertEqual(w.frame, expected) }
        c.handleDragEvent(up)
        XCTAssertEqual(w.frame, expected)
        XCTAssertEqual(c.undoStack.count, 1)
        c.undoArrangement()
      }
      // All the Shift motion occurred between two 30 Hz pointer samples.
      let motion = try XCTUnwrap(
        NSEvent.mouseEvent(
          with: .leftMouseDragged, location: region,
          modifierFlags: [.shift], timestamp: 1, windowNumber: 0, context: nil, eventNumber: 1,
          clickCount: 1, pressure: 1))
      start()
      c.handleDragEvent(motion)
      move(to: edge)
      c.handleDragEvent(up)
      XCTAssertEqual(w.frame, expected)
      XCTAssertEqual(c.undoStack.count, 1)
      c.undoArrangement()
      XCTAssertEqual(w.frame, original)

      // The release can also be noticed by the poll before mouse-up, with
      // no previous preview. This path still needs a lock and just one Undo.
      start()
      c.handleDragEvent(motion)
      move(to: region)
      c.readDragInput = { (region, true, false) }
      c.timer?.fire()
      XCTAssertEqual(c.shiftSession?.locked?.index, 0)
      XCTAssertNil(c.shiftSession?.panel)
      XCTAssertEqual(w.frame, expected)
      c.handleDragEvent(up)
      XCTAssertEqual(c.undoStack.count, 1)
      c.undoArrangement()
      XCTAssertEqual(w.frame, original)
      XCTAssertNil(c.lastShiftMotion)
      XCTAssertNil(c.shiftReleasePoint)

      // A Shift-drag over text alone provides no evidence that the window moved.
      start()
      c.handleDragEvent(motion)
      c.handleDragEvent(up)
      XCTAssertTrue(c.undoStack.isEmpty)
      XCTAssertNil(c.shiftSession)
      XCTAssertEqual(w.frame, original)
    }
  }

  @MainActor func testShiftJitterAndFocusLossWithDisposableWindow() async throws {
    try await withDisposableWindow { w, screen, original in
      let suite = "OpenTileShiftJitter." + UUID().uuidString
      let store = try XCTUnwrap(UserDefaults(suiteName: suite))
      defer { store.removePersistentDomain(forName: suite) }
      let c = Controller(dragPreferences: store)
      defer { c.cancelDrag() }
      c.toggle.state = .on
      c.preview.ignoresMouseEvents = true
      c.focusedDragWindow = { w }
      let mouse = CGPoint(x: convert(original).minX + 25, y: convert(original).maxY - 12)
      let edge = CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY)
      let moved = original.offsetBy(dx: edge.x - mouse.x, dy: mouse.y - edge.y)
      c.readDragInput = { (edge, true, false) }
      func drag(to point: CGPoint, shift: Bool) throws {
        let event = try XCTUnwrap(
          NSEvent.mouseEvent(
            with: .leftMouseDragged, location: point, modifierFlags: shift ? [.shift] : [],
            timestamp: 0, windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)
        )
        c.handleDragEvent(event)
      }
      // Tiny motion during a tap of Shift must not claim the next normal drag.
      for dx: CGFloat in [1, 2, 5] {
        c.trackingDrag = true
        c.drag = (w, original, mouse)
        try drag(to: CGPoint(x: mouse.x + dx, y: mouse.y), shift: true)
        try drag(to: edge, shift: false)
        w.move(moved)
        c.timer?.fire()
        XCTAssertNil(c.shiftSession?.locked)
        XCTAssertEqual(c.pending?.destination, .tile(.left))
        c.finishDrag(at: edge, shift: false)
        XCTAssertEqual(w.frame, c.target(.left, screen, original))
        XCTAssertEqual(c.undoStack.count, 1)
        if !c.undoStack.isEmpty { c.undoArrangement() }
      }
      // Focus can change after preview but before the next watchdog check.
      c.trackingDrag = true
      c.drag = (w, original, mouse)
      w.move(moved)
      c.updateDrag(w, original, mouse, edge, shift: false)
      XCTAssertTrue(c.preview.isVisible)
      c.focusedDragWindow = { nil }
      c.finishDrag(at: edge, shift: false)
      XCTAssertEqual(w.frame, moved)
      XCTAssertTrue(c.undoStack.isEmpty)
      XCTAssertFalse(c.preview.isVisible)
      XCTAssertNil(c.shiftSession)
    }
  }
}
