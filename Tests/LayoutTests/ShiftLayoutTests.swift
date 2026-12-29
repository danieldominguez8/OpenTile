import CoreGraphics
import Foundation
import Layout
import XCTest

final class ShiftLayoutTests: XCTestCase {
  let bounds = CGRect(x: -1283, y: 61, width: 1283, height: 775)

  func testPercentageDisplayMatchesClampedStepperAtHalfPercent() {
    var layout = ShiftLayout(.thirds)
    for cut in 90...420 {
      layout.move(.vertical, to: 0)
      layout.move(.secondVertical, to: CGFloat(cut + 90) / 600)
      layout.move(.vertical, to: 1)
      XCTAssertEqual(
        layout.percentage(.vertical), layout.percentageRange(for: .vertical).upperBound,
        "cut \(cut)")
    }
  }

  func testNumericControlsFollowNeighboringDividers() {
    var layout = ShiftLayout(.sixths)
    XCTAssertEqual(layout.percentageRange(for: .vertical), 15...52)
    XCTAssertEqual(layout.percentageRange(for: .secondVertical), 48...85)
    XCTAssertEqual(layout.percentageRange(for: .horizontal), 15...85)
    layout.move(.secondVertical, to: 0.60)
    XCTAssertEqual(layout.percentageRange(for: .vertical), 15...45)
    layout.move(.vertical, to: 0.45)
    XCTAssertEqual(layout.percentageRange(for: .secondVertical), 60...85)
  }

  func testHandlesStayClearOfDividerIntersections() {
    for preset in ShiftLayout.Preset.allCases {
      var grid = ShiftLayout(preset)
      grid.move(.vertical, to: 0.73)
      grid.move(.horizontal, to: 0.27)
      for divider in grid.dividers {
        let along = grid.handlePosition(divider)
        XCTAssertTrue(grid.span(divider).contains(along))
        for crossing in grid.dividers where divider.isVertical != crossing.isVertical {
          XCTAssertGreaterThanOrEqual(abs(along - grid.fraction(crossing)), 0.07)
        }
      }
    }
  }

  func testQuarterSelectionAndGapsMatchExistingTiles() {
    let grid = ShiftLayout()
    let visible = flip(bounds, primaryHeight: 1200)
    let tiles: [Tile] = [.nw, .ne, .sw, .se]
    for gap: CGFloat in [0, 7, 32] {
      let frames = grid.frames(in: bounds, gap: gap)
      XCTAssertEqual(frames.count, 4)
      for (i, tile) in tiles.enumerated() {
        let manual = DragDestination.tile(tile).frame(
          in: bounds, original: bounds, zones: [], gap: gap)
        XCTAssertEqual(frames[i], manual)
        let pointer = flip(frames[i], primaryHeight: 1200)
        XCTAssertEqual(grid.index(at: CGPoint(x: pointer.midX, y: pointer.midY), in: visible), i)
      }
    }
  }

  func testEveryPresetTilesTheWholeUsableDisplay() {
    for preset in ShiftLayout.Preset.allCases {
      var layout = ShiftLayout(preset)
      for limit in [-1, 0, 1] {
        for divider in layout.dividers where limit != 0 {
          layout.move(divider, to: limit < 0 ? 0 : 1)
        }
        let frames = layout.frames(in: bounds)
        XCTAssertEqual(frames.count, preset.count)
        var area: CGFloat = 0
        for (i, frame) in frames.enumerated() {
          XCTAssertTrue(bounds.contains(frame))
          XCTAssertFalse(frame.isEmpty)
          for other in frames.dropFirst(i + 1) { XCTAssertFalse(frame.intersects(other)) }
          area += frame.width * frame.height
        }
        XCTAssertEqual(area, bounds.width * bounds.height)
        XCTAssertEqual(ShiftLayout(data: layout.data), layout)
      }
    }
  }

  func testDisplayEdgesAndSharedBoundaries() {
    let grid = ShiftLayout()
    let visible = CGRect(x: -1200, y: -900, width: 1200, height: 800)
    XCTAssertEqual(grid.index(at: CGPoint(x: -1140, y: -80), in: visible), 0)
    XCTAssertEqual(grid.index(at: CGPoint(x: 0, y: -940), in: visible), 3)
    XCTAssertEqual(grid.index(at: CGPoint(x: -600, y: -500), in: visible), 3)
    XCTAssertEqual(grid.index(at: CGPoint(x: -600.1, y: -499.9), in: visible), 0)
    XCTAssertNil(grid.index(at: CGPoint(x: CGFloat.nan, y: 0), in: visible))
    XCTAssertNil(grid.index(at: .zero, in: .zero))
    XCTAssertTrue(grid.frames(in: .zero).isEmpty)
  }

  func testCustomSplitsAreBoundedAndSharedByHitAndTarget() {
    var grid = ShiftLayout()
    grid.move(.vertical, to: 0.7)
    grid.move(.horizontal, to: 0.35)
    let display = CGRect(x: 0, y: 0, width: 1000, height: 800)
    XCTAssertEqual(grid.frames(in: display)[0], CGRect(x: 0, y: 0, width: 700, height: 280))
    XCTAssertEqual(grid.index(at: CGPoint(x: 650, y: 590), in: display), 0)
    XCTAssertEqual(grid.index(at: CGPoint(x: 720, y: 590), in: display), 1)
    let saved = grid
    grid.move(.vertical, to: .infinity)
    grid.move(.horizontal, to: .nan)
    grid.move(.secondVertical, to: 0.5)
    XCTAssertEqual(grid, saved)
    grid.move(.vertical, to: 0)
    XCTAssertGreaterThanOrEqual(grid.frames(in: display)[0].width, 100)
  }

  func testMalformedLayoutFallsBackToFourQuarters() {
    for raw in [
      "", "not a layout", "{}", #"{"preset":"sixths","cuts":[599,10,42]}"#,
      #"{"preset":"quarters","cuts":[100,100,100]}"#,
      #"{"preset":"thirds","cuts":[200,200]}"#,
      #"{"preset":"quarters","cuts":[9000000000,-10]}"#,
    ] {
      XCTAssertEqual(ShiftLayout(data: Data(raw.utf8)), ShiftLayout())
    }
  }
}
