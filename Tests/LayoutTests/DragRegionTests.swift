import CoreGraphics
import Layout
import XCTest

final class DragRegionTests: XCTestCase {
  let screen = CGRect(x: -1201, y: 305, width: 1201, height: 805)
  let original = CGRect(x: -900, y: 550, width: 342, height: 224)

  func testHorizontalThirdsUseTheWholeWidthAndExactFractionalBoundaries() {
    let map = DragRegions()
    for display in [
      screen, CGRect(x: 0, y: 0, width: 1800, height: 1000),
      CGRect(x: 243, y: -817, width: 1583, height: 817),
    ] {
      let a = display.minX + display.width / 3
      let b = display.minX + 2 * display.width / 3
      let rows: [(CGFloat, DragRegion, DragRegion, DragRegion)] = [
        (display.minY, .bottomLeft, .bottom, .bottomRight),
        (display.maxY, .topLeft, .top, .topRight),
      ]
      for (y, left, center, right) in rows {
        for (x, expected) in [
          (display.minX, left), (display.minX + display.width * 0.23, left),
          (a.nextDown, left), (a, center), (display.midX, center), (b.nextDown, center),
          (b, right), (display.maxX - display.width * 0.23, right), (display.maxX, right),
        ] {
          XCTAssertEqual(map.region(at: CGPoint(x: x, y: y), in: display), expected)
        }
      }
    }
  }

  func testSidesStayHalvesRightUpToTheHorizontalStrips() {
    let map = DragRegions()
    for (x, side) in [(screen.minX, Tile.left), (screen.maxX, .right)] {
      for y in [screen.minY + 7, screen.minY + 24, screen.midY, screen.maxY - 7] {
        XCTAssertEqual(map.hit(at: CGPoint(x: x, y: y), in: screen), .tile(side))
      }
    }
    for (fraction, column) in [(0.25, Tile.west), (0.5, .centerColumn), (0.75, .east)] {
      let point = CGPoint(x: screen.minX + screen.width * fraction, y: screen.minY + 3)
      XCTAssertEqual(map.hit(at: point, in: screen), .tile(column))
    }
  }

  func testAllEightDefaultsAndExactOutsideEdges() {
    let map = DragRegions()
    let cases: [(CGFloat, CGFloat, DragRegion, Tile)] = [
      (0, 0, .bottomLeft, .west), (600, 0, .bottom, .centerColumn), (1201, 0, .bottomRight, .east),
      (0, 400, .left, .left), (1201, 400, .right, .right),
      (0, 805, .topLeft, .wideLeft), (600, 805, .top, .fill), (1201, 805, .topRight, .wideRight),
    ]
    for (x, y, region, tile) in cases {
      let p = CGPoint(x: screen.minX + x, y: screen.minY + y)
      XCTAssertEqual(map.region(at: p, in: screen), region)
      XCTAssertEqual(map.hit(at: p, in: screen), .tile(tile))
    }
    for p in [CGPoint(x: 1, y: 700), CGPoint(x: -900, y: 700), CGPoint(x: -1194, y: 312)] {
      XCTAssertNil(map.region(at: p, in: screen))
    }
  }

  func testHorizontalStripsTakePriorityEvenWhenDisabled() {
    var map = DragRegions()
    XCTAssertEqual(
      map[.bottomLeft].frame(in: screen, original: original, zones: Zone.starter, gap: 0),
      CGRect(x: -1201, y: 305, width: 400, height: 805))
    for (region, x, y, step, side) in [
      (DragRegion.bottomLeft, screen.minX, screen.minY, CGFloat(1), Tile.left),
      (.bottomRight, screen.maxX, screen.minY, 1, .right),
      (.topLeft, screen.minX, screen.maxY, -1, .left),
      (.topRight, screen.maxX, screen.maxY, -1, .right),
    ] {
      map.setDepth(17, for: region)
      let contact = CGPoint(x: x, y: y + 17 * step)
      XCTAssertEqual(map.hit(at: contact, in: screen), .tile(region.defaultTile))
      map[region] = .off
      XCTAssertNil(map.hit(at: CGPoint(x: x, y: y), in: screen))
      XCTAssertNil(map.hit(at: contact, in: screen))
      XCTAssertEqual(map.hit(at: CGPoint(x: x, y: y + 18 * step), in: screen), .tile(side))
    }
  }

  func testResizingTriggerRegionsAndPersistence() {
    var map = DragRegions()
    map.setDepth(18, for: .left)
    map.setDepth(14, for: .bottomLeft)
    map[.bottomLeft] = .zone(2)
    map[.right] = .off
    XCTAssertEqual(map.hit(at: CGPoint(x: -1183, y: 319), in: screen), .zone(2))
    XCTAssertEqual(map.hit(at: CGPoint(x: -1183, y: 320), in: screen), .tile(.left))
    XCTAssertNil(map.hit(at: CGPoint(x: -1182, y: 320), in: screen))
    XCTAssertNil(map.hit(at: CGPoint(x: -600, y: 319), in: screen))
    XCTAssertNil(map.hit(at: CGPoint(x: 0, y: 805), in: screen))
    XCTAssertEqual(map.depth(for: .topRight), 6)
    XCTAssertEqual(map.depth(for: .right), 6)
    let loaded = DragRegions(raw: map.raw)
    XCTAssertEqual(loaded, map)
    XCTAssertEqual(DragRegions(raw: "bad"), DragRegions())
    XCTAssertEqual(DragRegions(raw: "{}"), DragRegions())
    map.reset(.bottomLeft)
    XCTAssertEqual(map[.bottomLeft], .tile(.west))
    XCTAssertEqual(map.depth(for: .bottomLeft), 6)
    XCTAssertEqual(map[.right], .off)
  }

  func testPlacementUsesActualSizeAndZoneOrientation() {
    let usable = CGRect(x: -1201, y: 335, width: 1201, height: 755)
    // AX coordinates have a top-left origin, unlike the pointer.
    let zone = Zone(0, 0, 100, 25)
    XCTAssertEqual(
      DragDestination.zone(1).frame(in: usable, original: original, zones: [zone], gap: 0),
      zone.frame(in: usable))
    XCTAssertNil(
      DragDestination.zone(3).frame(in: usable, original: original, zones: [zone], gap: 0))
    XCTAssertNil(DragDestination.off.frame(in: usable, original: original, zones: [], gap: 0))
    XCTAssertEqual(
      DragDestination.tile(.center).frame(in: usable, original: original, zones: [], gap: 10)?.size,
      original.size)
    let lower = DragDestination.tile(.lower).frame(
      in: usable, original: original, zones: [], gap: 9)!
    XCTAssertEqual(lower.maxY, usable.maxY - 9)
    XCTAssertEqual(lower.minX, usable.minX + 9)
    for tile in Tile.allCases where tile != .center && tile != .restore {
      let appkitFrame = flip(usable, primaryHeight: 1440)
      let expected = flip(
        spaced(tile.frame(in: appkitFrame)!, in: appkitFrame, gap: 9), primaryHeight: 1440)
      XCTAssertEqual(
        DragDestination.tile(tile).frame(in: usable, original: original, zones: [], gap: 9),
        expected)
    }
  }

  func testDisplaySeamsAndExactMaximum() {
    let right = screen.offsetBy(dx: 1201, dy: 0)
    let above = screen.offsetBy(dx: 0, dy: 805)
    let bounds = [screen, right, above]
    XCTAssertEqual(DragRegions.display(at: CGPoint(x: 0, y: 400), in: bounds), 1)
    XCTAssertEqual(DragRegions.display(at: CGPoint(x: -600, y: 1110), in: bounds), 2)
    XCTAssertEqual(DragRegions.display(at: CGPoint(x: 1201, y: 1110), in: bounds), 1)
    XCTAssertNil(DragRegions.display(at: CGPoint(x: 1100, y: 1200), in: bounds))
    XCTAssertNil(DragRegions.display(at: .zero, in: []))
  }
}

extension DragRegionTests {
  func testAllDestinationsPersistIndependentlyWithoutChangingShortcutOrder() {
    let choices = DragDestination.choices
    XCTAssertEqual(choices.count, 32)
    XCTAssertEqual(Set(choices.map(\.key)).count, choices.count)
    XCTAssertFalse(choices.contains(.tile(.restore)))
    for choice in choices {
      var map = DragRegions()
      map[.bottomLeft] = choice
      let loaded = DragRegions(raw: map.raw)
      XCTAssertEqual(loaded[.bottomLeft], choice)
      for r in DragRegion.allCases where r != .bottomLeft {
        XCTAssertEqual(loaded[r], .tile(r.defaultTile))
      }
    }
  }
  func testDamagedAndFuturePreferencesAreSafe() {
    let map = DragRegions(
      raw:
        #"{"left":{"action":"left-column","size":9999},"top":{"action":"bogus","size":4},"bottomRight":{"action":"zone3","size":-20},"unknown":{"action":"off","size":10}}"#
    )
    XCTAssertEqual(map[.left], .tile(.west))
    XCTAssertEqual(map.depth(for: .left), DragRegion.depthRange.upperBound)
    XCTAssertEqual(map[.top], .tile(.fill))
    XCTAssertEqual(map[.bottomRight], .zone(3))
    XCTAssertEqual(map.depth(for: .bottomRight), DragRegion.depthRange.lowerBound)
    XCTAssertFalse(map.raw.contains("unknown"))
    var restored = map
    for r in DragRegion.allCases { restored.reset(r) }
    XCTAssertEqual(restored, DragRegions())
  }
  func testAllEdgesCanBeResizedAndDisabledIndividually() {
    let bounds = CGRect(x: 0, y: 0, width: 900, height: 900)
    for (r, p) in [
      (DragRegion.left, CGPoint(x: 15, y: 450)), (.right, CGPoint(x: 885, y: 450)),
      (.topLeft, CGPoint(x: 150, y: 885)), (.topRight, CGPoint(x: 750, y: 885)),
      (.bottomLeft, CGPoint(x: 150, y: 15)), (.bottomRight, CGPoint(x: 750, y: 15)),
      (.top, CGPoint(x: 450, y: 885)), (.bottom, CGPoint(x: 450, y: 15)),
    ] {
      var map = DragRegions()
      XCTAssertNil(map.hit(at: p, in: bounds))
      map.setDepth(15, for: r)
      XCTAssertEqual(map.hit(at: p, in: bounds), .tile(r.defaultTile))
      for other in DragRegion.allCases where other != r {
        XCTAssertEqual(map.depth(for: other), 6)
      }
      map[r] = .off
      XCTAssertNil(map.hit(at: p, in: bounds))
    }
  }
  func testDepthClampsWithoutStealingCenterOnTinyDisplay() {
    var map = DragRegions()
    for region in DragRegion.allCases {
      map.setDepth(Int.max, for: region)
    }
    let small = CGRect(x: -50, y: 50, width: 100, height: 80)
    XCTAssertEqual(map.region(at: CGPoint(x: -50, y: 90), in: small), .left)
    XCTAssertEqual(map.region(at: CGPoint(x: 0, y: 50), in: small), .bottom)
    XCTAssertNil(map.hit(at: CGPoint(x: 0, y: 90), in: small))
    XCTAssertNil(map.hit(at: .zero, in: .zero))
    XCTAssertNil(map.hit(at: CGPoint(x: CGFloat.nan, y: 5), in: screen))
  }
}

extension DragRegionTests {
  func testOneBadRuleCannotEraseOtherOverrides() {
    let input =
      #"{"bottomLeft":{"action":"left-column"},"left":{"action":"off","size":8},"right":{"action":"right","size":"wrong"},"top":{"size":21},"bottomRight":false,"topLeft":null,"bottom":{"action":"unrecognized","size":17}}"#
    let map = DragRegions(raw: input)
    XCTAssertEqual(map[.bottomLeft], .tile(.west))
    XCTAssertEqual(map.depth(for: .bottomLeft), 6)
    XCTAssertEqual(map[.left], .off)
    XCTAssertEqual(map.depth(for: .left), 8)
    XCTAssertEqual(map[.right], .tile(.right))
    XCTAssertEqual(map.depth(for: .right), 6)
    XCTAssertEqual(map[.top], .tile(.fill))
    XCTAssertEqual(map.depth(for: .top), 21)
    XCTAssertEqual(map[.bottomRight], .tile(.east))
    XCTAssertEqual(map[.bottom], .tile(.centerColumn))
    XCTAssertEqual(map.depth(for: .bottom), 17)
    XCTAssertEqual(DragRegions(raw: map.raw), map)
  }

  func testOldDefaultQuartersWithCustomReachAdoptTheNewThirds() {
    let widths =
      #"{"topLeft":{"action":"top-left","size":62},"topRight":{"action":"top-right","size":105},"bottomLeft":{"action":"bottom-left","size":192},"bottomRight":{"action":"bottom-right","size":400}}"#
    let map = DragRegions(legacyRaw: widths)
    XCTAssertEqual(map[.bottomLeft], .tile(.west))
    XCTAssertEqual(map[.bottomRight], .tile(.east))
    XCTAssertEqual(map[.topLeft], .tile(.wideLeft))
    XCTAssertEqual(map[.topRight], .tile(.wideRight))
    XCTAssertEqual(map, DragRegions())
    // An explicit quarter in the updated editor is a valid choice.
    var edited = map
    edited[.bottomLeft] = .tile(.sw)
    XCTAssertEqual(DragRegions(raw: edited.raw)[.bottomLeft], .tile(.sw))
  }

  func testLegacySettingsIgnoreCornerWidthsAndKeepCustomActions() {
    let customColumn = #"{"bottomLeft":{"action":"left-column","size":192}}"#
    XCTAssertEqual(DragRegions(legacyRaw: customColumn), DragRegions())
    let map = DragRegions(
      legacyRaw:
        #"{"top":{"action":"off","size":16},"topLeft":{"action":"right-column","size":400},"topRight":false,"bottom":{"action":"zone1"},"bottomRight":{"action":"off","size":38},"left":{"size":8}}"#
    )
    XCTAssertEqual(map[.top], .off)
    XCTAssertEqual(map[.topLeft], .tile(.east))
    XCTAssertEqual(map[.topRight], .tile(.wideRight))
    XCTAssertEqual(map[.bottom], .zone(1))
    XCTAssertEqual(map[.bottomRight], .off)
    XCTAssertEqual(map.depth(for: .left), 8)
    for segment in [DragRegion.topLeft, .top, .topRight] {
      XCTAssertEqual(map.depth(for: segment), 16)
    }
    XCTAssertEqual(map.depth(for: .bottomRight), 6)
    XCTAssertEqual(DragRegions(raw: map.raw), map)
  }
}
