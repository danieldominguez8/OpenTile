import AppKit
import Layout
import XCTest

@testable import OpenTile

final class NeighborControllerTests: XCTestCase {
  @MainActor func testSizePreferences() throws {
    let name = UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    let c = Controller(dragPreferences: store)
    store.set(["a": [400.0, 300.0]], forKey: "appSizes")
    XCTAssertNil(c.rememberedSize("a"))
    store.set(true, forKey: "rememberAppSize")
    XCTAssertEqual(c.rememberedSize("a"), CGSize(width: 400, height: 300))
    XCTAssertNil(c.rememberedSize("b"))
  }

  @MainActor func testNeighborWithDisposableWindow() async throws {
    try await checkPair(replaced: false)
  }
  @MainActor func testCoveredTileWithDisposableWindow() async throws {
    try await checkPair(replaced: true)
  }
  @MainActor func testLargerReplacementWithDisposableWindow() async throws {
    try await checkPair(replaced: true, extraWidth: 4)
  }
  @MainActor private func checkPair(replaced: Bool, extraWidth: CGFloat = 0) async throws {
    let expected = replaced ? 3 : 2
    guard let path = ProcessInfo.processInfo.environment["OPENTILE_DRAG_FIXTURE"] else {
      throw XCTSkip("Run scripts/test-drag-regions")
    }
    _ = NSApplication.shared
    let name = UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: name))
    let c = Controller(dragPreferences: store)
    let process = Process()
    defer {
      c.resetNeighbors()
      store.removePersistentDomain(forName: name)
      if process.isRunning { process.terminate() }
    }
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = replaced ? ["--pair", "--replacement"] : ["--pair"]
    try process.run()
    let ax = AXUIElementCreateApplication(process.processIdentifier)
    var list = [AXUIElement]()
    for _ in 0..<60 {
      try await Task.sleep(nanoseconds: 100_000_000)
      var value: CFTypeRef?
      if AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &value) == .success,
        let values = value as? [AXUIElement], values.count == expected
      {
        list = values
        break
      }
    }
    guard list.count == expected else { return XCTFail("Need two disposable windows") }
    let screen = try XCTUnwrap(NSScreen.screens.first)
    let bounds = convert(screen.visibleFrame)
    let fixturePID = process.processIdentifier
    c.visibleInventory = { VisibleWindow.current().filter { $0.pid == fixturePID } }
    c.pendingSizeRestores[fixturePID] = UUID()
    let w = Window(element: list[0])
    let other = Window(element: list[1])
    let plans = c.split([w, other], on: screen, style: .columns)
    store.set(true, forKey: "fillClosedTile")
    XCTAssertEqual(c.place(plans), 2)
    XCTAssertNil(c.pendingSizeRestores[fixturePID])
    try await Task.sleep(nanoseconds: 650_000_000)
    XCTAssertEqual(c.watched.count, 2)
    store.set(true, forKey: "neighborSnap")
    let start = plans[0].target
    c.drag = (w, start, .zero)
    let point = CGPoint(x: screen.frame.midX, y: screen.frame.midY)
    let edge = CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY)
    c.dragRegions[.left] = .off
    XCTAssertNil(
      c.alignNeighbor(
        current: start.offsetBy(dx: 6, dy: 0), point: edge, shift: false, releasing: false))
    XCTAssertEqual(
      c.alignNeighbor(
        current: start.offsetBy(dx: 6, dy: 0), point: point, shift: false, releasing: false)?.frame,
      start)
    c.neighborSnapshot = []
    XCTAssertEqual(
      c.alignNeighbor(
        current: start.offsetBy(dx: 6, dy: 0), point: point, shift: false, releasing: true)?.frame,
      start)
    c.cancelDrag()
    if replaced {
      let replacement = Window(element: list[2])
      var frame = plans[1].target
      frame.origin.x -= extraWidth
      frame.size.width += extraWidth
      replacement.move(frame, within: bounds)
      XCTAssertEqual(replacement.frame, frame)
    } else {
      NotificationCenter.default.addObserver(
        c, selector: #selector(Controller.resetNeighbors),
        name: Notification.Name("OpenTileResetNeighbors"), object: nil)
      defer { NotificationCenter.default.removeObserver(c) }
      NotificationCenter.default.addObserver(
        c, selector: #selector(Controller.resetSizeWrites),
        name: Notification.Name("OpenTileResetSizeWrites"), object: nil)
      let token = c.sizeEpoch
      Preferences().invalidateSizeWrites()
      XCTAssertNotEqual(token, c.sizeEpoch)
      XCTAssertEqual(c.watched.count, 2)
    }
    var close: CFTypeRef?
    XCTAssertEqual(
      AXUIElementCopyAttributeValue(other.element, kAXCloseButtonAttribute as CFString, &close),
      .success)
    guard let close else { return XCTFail("Close button missing") }
    XCTAssertEqual(
      AXUIElementPerformAction(close as! AXUIElement, kAXPressAction as CFString), .success)
    for _ in 0..<25 where w.frame == start { try await Task.sleep(nanoseconds: 70_000_000) }
    if replaced {
      XCTAssertEqual(w.frame, start)
      return
    }
    XCTAssertEqual(w.frame, start.union(plans[1].target))
    XCTAssertTrue(bounds.contains(try XCTUnwrap(w.frame)))
    c.undoArrangement()
    XCTAssertEqual(w.frame, start)
    print("Verified magnetic snap, disabled edge, close recovery and Undo")
  }
}
