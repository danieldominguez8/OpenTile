import CoreGraphics
import Layout
import XCTest

final class NeighborTests: XCTestCase {
  let b = CGRect(x: -1000, y: 45, width: 1000, height: 750)
  let left = CGRect(x: -990, y: 55, width: 485, height: 730)
  let right = CGRect(x: -495, y: 55, width: 485, height: 730)
  func testSnapAndGap() {
    XCTAssertEqual(
      Neighbors.align(left.offsetBy(dx: 6, dy: 0), with: [right], in: b, gap: 10), left)
    XCTAssertEqual(
      Neighbors.align(right.offsetBy(dx: -7, dy: 0), with: [left], in: b, gap: 10), right)
    XCTAssertNil(Neighbors.align(right.offsetBy(dx: 16, dy: 0), with: [left], in: b, gap: 10))
    XCTAssertNil(Neighbors.align(right, with: [left.offsetBy(dx: 0, dy: 780)], in: b, gap: 10))
    XCTAssertNil(Neighbors.align(left, with: [left], in: b, gap: 10))
  }
  func testHorizontalSeam() {
    let a = CGRect(x: -900, y: 55, width: 480, height: 300)
    let other = a.offsetBy(dx: 0, dy: 310)
    XCTAssertEqual(Neighbors.align(a.offsetBy(dx: 0, dy: 4), with: [other], in: b, gap: 10), a)
    XCTAssertEqual(Neighbors.join(a, other, in: b, gap: 10), a.union(other))
    XCTAssertNil(Neighbors.join(a, other.offsetBy(dx: 2, dy: 0), in: b, gap: 10))
  }
  func testOnlyFullAdjacentSides() {
    XCTAssertEqual(Neighbors.join(left, right, in: b, gap: 10), left.union(right))
    XCTAssertNil(Neighbors.join(left, right.offsetBy(dx: 0, dy: 6), in: b, gap: 10))
    XCTAssertNil(Neighbors.join(left, right.offsetBy(dx: -14, dy: 0), in: b, gap: 10))
    XCTAssertNil(Neighbors.join(left, right, in: b, gap: 0))
    XCTAssertNil(Neighbors.join(left, right, in: b.insetBy(dx: 20, dy: 20), gap: 10))
  }
  func testSafeSizeRestoration() {
    XCTAssertEqual(
      Neighbors.restore(size: CGSize(width: 400, height: 320), frame: right, bounds: b),
      CGRect(x: right.minX, y: right.minY, width: 400, height: 320))
    XCTAssertEqual(
      Neighbors.restore(size: CGSize(width: 1900, height: 900), frame: right, bounds: b), b)
    XCTAssertNil(Neighbors.restore(size: .zero, frame: right, bounds: b))
    XCTAssertNil(
      Neighbors.restore(size: CGSize(width: CGFloat.infinity, height: 300), frame: right, bounds: b)
    )
  }
}
