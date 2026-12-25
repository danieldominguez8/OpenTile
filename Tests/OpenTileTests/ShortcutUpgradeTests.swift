import Layout
import XCTest

@testable import OpenTile

final class ShortcutUpgradeTests: XCTestCase {
  func testOldShortcutsPreservedAfterReorder() {
    var legacy = Array(TileKey.defaults.prefix(30))
    legacy[0] = TileKey(key: "q", modifiers: 1)
    legacy[1] = TileKey(key: "", modifiers: 0)
    let loaded = TileKey.load(legacy: legacy, named: nil)
    XCTAssertEqual(Array(loaded.prefix(30)), legacy)
    XCTAssertEqual(loaded.count, TileKey.namesByAction.count)
    XCTAssertEqual(loaded[29].key, "Space")
    let named = Dictionary(uniqueKeysWithValues: zip(TileKey.namesByAction, loaded))
    XCTAssertEqual(TileKey.load(legacy: nil, named: named), loaded)
    XCTAssertEqual(TileKey.namesByAction[10], "tile.bottom-third")
    XCTAssertEqual(TileKey.namesByAction[37], "action.zone3")
  }
  func testInvalidBinding() {
    XCTAssertEqual(
      TileKey.load(legacy: [TileKey(key: "q", modifiers: 65)], named: nil), TileKey.defaults)
  }
}
extension ShortcutUpgradeTests {
  func testCompositionRuleWindow() {
    let now = Date()
    XCTAssertTrue(ComposerLaunch.covers(start: now, launch: now))
    XCTAssertFalse(ComposerLaunch.covers(start: now, launch: now.addingTimeInterval(0.5)))
    XCTAssertFalse(ComposerLaunch.covers(start: now, launch: now.addingTimeInterval(-4)))
    XCTAssertFalse(ComposerLaunch.covers(start: now, launch: now.addingTimeInterval(20)))
  }
}
