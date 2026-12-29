import CoreGraphics
import Layout
import XCTest

final class LayoutTests: XCTestCase {
  let screen = CGRect(x: -1201, y: 250, width: 1201, height: 801)
  func testMinimumHeight() {
    let bounds = CGRect(x: 0, y: 30, width: 2560, height: 1410)
    let target = CGRect(x: 0, y: 970, width: 2560, height: 470)
    XCTAssertEqual(fittedOrigin(target, actual: target.size, bounds: bounds), target.origin)
    let actual = CGSize(width: 2560, height: 600)
    XCTAssertEqual(fittedOrigin(target, actual: actual, bounds: bounds).y, 840)
  }
  func testThirds() throws {
    let r = CGRect(x: -1201, y: 250, width: 1201, height: 803)
    func frame(_ tile: Tile) throws -> CGRect { try XCTUnwrap(tile.frame(in: r)) }
    let bottom = try frame(.lower)
    let middle = try frame(.middle)
    let top = try frame(.upper)
    XCTAssertEqual(bottom, CGRect(x: -1201, y: 250, width: 1201, height: 267))
    XCTAssertEqual(middle.minY, bottom.maxY)
    XCTAssertEqual(top.minY, middle.maxY)
    XCTAssertEqual(top.height, 268)
    XCTAssertEqual(bottom.union(middle).union(top), r)
    XCTAssertEqual(try frame(.upperTwo), middle.union(top))
    XCTAssertEqual(try frame(.lowerTwo), bottom.union(middle))
    let left = try frame(.lowerLeft)
    let right = try frame(.lowerRight)
    XCTAssertEqual(left.maxX, right.minX)
    XCTAssertEqual(left.width, 600)
    XCTAssertEqual(left.union(right), bottom)
  }
  func testCoverage() {
    for group: [Tile] in [[.left, .right], [.top, .bottom], [.nw, .ne, .sw, .se], [.fill]] {
      let frames = group.compactMap { $0.frame(in: screen) }
      XCTAssertEqual(frames.reduce(CGRect.null) { $0.union($1) }, screen)
      XCTAssertEqual(frames.reduce(0) { $0 + $1.width * $1.height }, screen.width * screen.height)
    }
  }
  func testEdges() {
    XCTAssertEqual(Tile.edge(CGPoint(x: -1200, y: 1050), in: screen), .wideLeft)
    XCTAssertEqual(Tile.edge(CGPoint(x: -1000, y: 250), in: screen), .west)
    XCTAssertEqual(Tile.edge(CGPoint(x: -250, y: 250), in: screen), .east)
    XCTAssertEqual(Tile.edge(CGPoint(x: -600, y: 1050), in: screen), .fill)
    XCTAssertEqual(Tile.edge(CGPoint(x: -2, y: 600), in: screen), .right)
    XCTAssertNil(Tile.edge(CGPoint(x: -600, y: 600), in: screen))
  }
  func testFlip() {
    XCTAssertEqual(flip(screen, primaryHeight: 900).minY, -151)
    XCTAssertEqual(flip(flip(screen, primaryHeight: 900), primaryHeight: 900), screen)
  }
}

extension LayoutTests {
  func testColumnsAndSixths() {
    for tiles: [Tile] in [
      [.west, .centerColumn, .east], [.wideLeft, .east], [.west, .wideRight],
      [.first, .second, .third, .fourth, .fifth, .sixth],
    ] {
      let frames = tiles.compactMap { $0.frame(in: screen) }
      XCTAssertEqual(frames.count, tiles.count)
      XCTAssertEqual(frames.reduce(0) { $0 + $1.width * $1.height }, screen.width * screen.height)
      for (i, r) in frames.enumerated() {
        XCTAssertTrue(screen.contains(r))
        for other in frames.dropFirst(i + 1) {
          XCTAssertEqual(r.intersection(other).width * r.intersection(other).height, 0)
        }
      }
    }
  }
  func testResize() {
    let a = CGRect(x: 0, y: 0, width: 400, height: 500)
    let b = CGRect(x: 400, y: 0, width: 400, height: 500)
    let end = CGRect(x: 0, y: 0, width: 475, height: 500)
    XCTAssertEqual(
      linkedFrame(start: a, end: end, neighbor: b), CGRect(x: 475, y: 0, width: 325, height: 500))
    XCTAssertNil(linkedFrame(start: a, end: end, neighbor: b.offsetBy(dx: 12, dy: 0)))
    XCTAssertNil(linkedFrame(start: a, end: a.offsetBy(dx: 12, dy: 0), neighbor: b))
    XCTAssertEqual(
      linkedFrame(
        start: a, end: CGRect(x: 0, y: 0, width: 400, height: 450),
        neighbor: a.offsetBy(dx: 0, dy: 500)), CGRect(x: 0, y: 450, width: 400, height: 550))
  }
}

extension LayoutTests {
  func testGapAndLinkedResize() {
    let left = spaced(Tile.left.frame(in: screen)!, in: screen, gap: 9)
    let right = spaced(Tile.right.frame(in: screen)!, in: screen, gap: 9)
    XCTAssertEqual(right.minX - left.maxX, 9)
    XCTAssertEqual(left.minX - screen.minX, 9)
    var resized = left
    resized.size.width += 40
    let adjusted = linkedFrame(start: left, end: resized, neighbor: right, gap: 9)
    XCTAssertEqual(adjusted?.minX, resized.maxX + 9)
    XCTAssertEqual(adjusted?.maxX, right.maxX)
  }
  func testDisplayTransfer() {
    let src = CGRect(x: -1600, y: 0, width: 1600, height: 900)
    let dest = CGRect(x: 0, y: -500, width: 900, height: 1600)
    XCTAssertEqual(
      transferred(Tile.right.frame(in: src)!, from: src, to: dest), Tile.right.frame(in: dest))
  }
}

extension LayoutTests {
  func testCycleSequence() {
    XCTAssertEqual(
      (0...4).map { Tile.left.cycled($0) }, [.left, .west, .wideLeft, .restore, .left])
    XCTAssertEqual(Tile.center.cycled(3), .center)
  }
  func testComplements() {
    for tile in Tile.allCases {
      guard let pair = tile.opposite else { continue }
      XCTAssertEqual(pair.opposite, tile)
      let a = tile.frame(in: screen)!
      let b = pair.frame(in: screen)!
      XCTAssertEqual(a.union(b), screen)
      XCTAssertEqual(a.width * a.height + b.width * b.height, screen.width * screen.height)
    }
  }
  func testZoneRoundingAndValidation() throws {
    XCTAssertFalse(Zone(91, 0, 10, 100).valid)
    XCTAssertFalse(Zone(-1, 0, 60, 20).valid)
    XCTAssertFalse(Zone(70, 25, 31, 30).valid)
    let zones = try JSONDecoder().decode([Zone].self, from: JSONEncoder().encode(Zone.starter))
    XCTAssertEqual(zones, Zone.starter)
    let r = zones.map { $0.frame(in: screen) }
    XCTAssertEqual(r[0].maxX, r[1].minX)
    XCTAssertEqual(r[1].maxY, r[2].minY)
    XCTAssertEqual(r.reduce(CGRect.null) { $0.union($1) }, screen)
  }
}

extension LayoutTests {
  func testEveryPresetAcrossDisplays() {
    for bounds in [
      screen, CGRect(x: 0, y: -1300, width: 997, height: 1300),
      CGRect(x: 310, y: 36, width: 1832, height: 1027),
    ] {
      for tile in Tile.allCases where tile != .restore {
        let target = tile.frame(in: bounds)!
        for gap: CGFloat in [0, 1, 9, 32] {
          let r = spaced(target, in: bounds, gap: gap)
          XCTAssertTrue(bounds.contains(r))
          XCTAssertFalse(r.isEmpty)
          let roundTrip = flip(flip(r, primaryHeight: 900), primaryHeight: 900)
          XCTAssertEqual(roundTrip.minY, r.minY, accuracy: 1e-9)
          XCTAssertEqual(roundTrip.minX, r.minX)
          XCTAssertEqual(roundTrip.size, r.size)
        }
      }
    }
  }
}
