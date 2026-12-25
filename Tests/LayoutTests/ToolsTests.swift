import CoreGraphics
import Layout
import XCTest

final class ToolsTests: XCTestCase {
  let screen = CGRect(x: -1201, y: 33, width: 1201, height: 803)
  func testMenuPreferences() {
    var prefs = TileMenuOrder()
    prefs.pin(.right)
    prefs.pin(.top)
    prefs.pin(.right)
    XCTAssertEqual(prefs.favorites, [.top])
    prefs.hide(.top)
    XCTAssertEqual(prefs.favorites, [])
    XCTAssertFalse(prefs.visible.contains(.top))
    XCTAssertEqual(TileMenuOrder(raw: prefs.raw), prefs)
    XCTAssertEqual(TileMenuOrder(raw: "bad"), TileMenuOrder())
  }
  func testRescue() {
    XCTAssertFalse(Arrange.lost(screen, on: [screen]))
    XCTAssertTrue(Arrange.lost(screen.offsetBy(dx: 1190, dy: 0), on: [screen]))
    XCTAssertTrue(Arrange.lost(screen.offsetBy(dx: 0, dy: -100), on: [screen]))
    XCTAssertEqual(Arrange.fit(screen.insetBy(dx: -200, dy: -120), in: screen), screen)
  }
  func testSplit() {
    for count in 1...12 {
      for mode in SplitStyle.allCases where mode != .custom {
        let rects = Arrange.split(count, in: screen, style: mode)
        XCTAssertEqual(rects.count, count)
        XCTAssertEqual(rects.reduce(0) { $0 + $1.width * $1.height }, screen.width * screen.height)
        for (i, r) in rects.enumerated() {
          XCTAssertTrue(screen.contains(r))
          for other in rects.dropFirst(i + 1) { XCTAssertTrue(r.intersection(other).isEmpty) }
        }
      }
    }
    XCTAssertTrue(Arrange.split(0, in: screen, style: .grid).isEmpty)
  }
  func testVacancy() {
    let box = CGRect(x: 0, y: 0, width: 900, height: 600)
    XCTAssertNil(Arrange.empty(in: box, avoiding: [box]))
    XCTAssertEqual(Arrange.empty(in: box, avoiding: []), box)
    XCTAssertEqual(
      Arrange.empty(
        in: box,
        avoiding: [
          CGRect(x: -100, y: -200, width: 400, height: 900),
          CGRect(x: 300, y: 0, width: 600, height: 100),
        ]), CGRect(x: 300, y: 100, width: 600, height: 500))
  }
  func testDrag() {
    XCTAssertEqual(
      Arrange.drag(screen, dx: 20, dy: -10, resizing: false), screen.offsetBy(dx: 20, dy: 10))
    let tiny = Arrange.drag(screen, dx: -1500, dy: 2000, resizing: true)
    XCTAssertEqual(tiny.size, CGSize(width: 120, height: 80))
    XCTAssertEqual(tiny.origin, screen.origin)
  }
  func testCommands() {
    XCTAssertEqual(Command.parse(["left", ""]), .tile(.left))
    XCTAssertTrue(Composition(name: "Test", style: .columns, apps: ["a", "org.app_2"]).valid)
    XCTAssertEqual(Command.parse(["bottom-third"]), .tile(.lower))
    XCTAssertEqual(Command.parse(["workspace", "My desk"]), .workspace("My desk"))
    XCTAssertNil(Command.parse(["workspace", ""]))
    XCTAssertNil(Command.parse(["left", "extra"]))
    XCTAssertNil(Command.parse(["sh", "-c", "echo"]))
    XCTAssertNil(Command.parse(["workspace", "bad\nname"]))
    XCTAssertEqual(
      Set(Tile.allCases.compactMap { Command.parse([$0.slug]) == .tile($0) ? $0.slug : nil }).count,
      Tile.allCases.count)
  }
  func testComposer() {
    XCTAssertTrue(Composition(name: "Dev", style: .columns, apps: ["a", "b"]).valid)
    XCTAssertFalse(Composition(name: "Dev", style: .columns, apps: ["a", "a"]).valid)
    XCTAssertFalse(Composition(name: "", style: .columns, apps: ["a", "b"]).valid)
    XCTAssertFalse(Composition(name: "Dev", style: .custom, apps: ["a", "b", "c", "d"]).valid)
  }
}

extension ToolsTests {
  func testFourteenColumnBoundaries() {
    let b = CGRect(x: 0, y: 0, width: 1004, height: 800)
    let frames = Arrange.split(14, in: b, style: .columns)
    for (left, right) in zip(frames, frames.dropFirst()) { XCTAssertEqual(left.maxX, right.minX) }
  }
  func testUsableVacancy() {
    let b = CGRect(x: 0, y: 0, width: 1000, height: 1000)
    let result = Arrange.empty(in: b, avoiding: [CGRect(x: 100, y: 90, width: 900, height: 910)])
    XCTAssertEqual(result, CGRect(x: 0, y: 0, width: 1000, height: 90))
  }
}

extension ToolsTests {
  func testLegacyWorkspaceName() {
    let legacy = String(repeating: "w", count: 121)
    XCTAssertEqual(Command.parse(["workspace", legacy]), .workspace(legacy))
    XCTAssertFalse(Command.validName("two\nlines"))
  }
}
