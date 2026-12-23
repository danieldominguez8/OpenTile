import CoreGraphics
import Foundation

public enum Tile: String, CaseIterable {
  case left = "Left half"
  case right = "Right half"
  case top = "Top half"
  case bottom = "Bottom half"
  case nw = "Top left"
  case ne = "Top right"
  case sw = "Bottom left"
  case se = "Bottom right"
  case upper = "Top third"
  case middle = "Middle third"
  case lower = "Bottom third"
  case upperTwo = "Top two thirds"
  case lowerTwo = "Bottom two thirds"
  case lowerLeft = "Bottom left third"
  case lowerRight = "Bottom right third"
  case fill = "Maximize"
  case restore = "Restore"

  case west = "Left column"
  case centerColumn = "Center column"
  case east = "Right column"
  case wideLeft = "Left two thirds"
  case wideRight = "Right two thirds"
  case first = "Upper left sixth"
  case second = "Upper middle sixth"
  case third = "Upper right sixth"
  case fourth = "Lower left sixth"
  case fifth = "Lower middle sixth"
  case sixth = "Lower right sixth"
  case center = "Center window"

  // AppKit coordinates, origin at bottom left.
  public func frame(in r: CGRect) -> CGRect? {
    guard self != .restore else { return nil }
    let low = r.minY + floor(r.height / 3)
    let high = r.minY + floor(2 * r.height / 3)
    func band(_ y: CGFloat, _ end: CGFloat) -> CGRect {
      CGRect(x: r.minX, y: y, width: r.width, height: end - y)
    }
    let a = r.minX + floor(r.width / 3)
    let b = r.minX + floor(2 * r.width / 3)
    func column(_ x: CGFloat, _ end: CGFloat) -> CGRect {
      CGRect(x: x, y: r.minY, width: end - x, height: r.height)
    }
    switch self {
    case .west: return column(r.minX, a)
    case .centerColumn: return column(a, b)
    case .east: return column(b, r.maxX)
    case .wideLeft: return column(r.minX, b)
    case .wideRight: return column(a, r.maxX)
    case .first, .second, .third, .fourth, .fifth, .sixth:
      let col: Tile =
        [.first, .fourth].contains(self)
        ? .west : ([.second, .fifth].contains(self) ? .centerColumn : .east)
      let row: Tile = [.first, .second, .third].contains(self) ? .top : .bottom
      return row.frame(in: col.frame(in: r)!)
    case .center: return r.insetBy(dx: r.width / 5, dy: r.height / 5)

    case .upper: return band(high, r.maxY)
    case .middle: return band(low, high)
    case .lower: return band(r.minY, low)
    case .upperTwo: return band(low, r.maxY)
    case .lowerTwo: return band(r.minY, high)
    case .lowerLeft: return Tile.left.frame(in: band(r.minY, low))
    case .lowerRight: return Tile.right.frame(in: band(r.minY, low))
    default: break
    }
    var f = r
    if [.left, .nw, .sw].contains(self) { f.size.width = floor(r.width / 2) }
    if [.right, .ne, .se].contains(self) {
      f.origin.x += floor(r.width / 2)
      f.size.width = r.maxX - f.minX
    }
    if [.bottom, .sw, .se].contains(self) { f.size.height = floor(r.height / 2) }
    if [.top, .nw, .ne].contains(self) {
      f.origin.y += floor(r.height / 2)
      f.size.height = r.maxY - f.minY
    }
    return f
  }

  public static func edge(_ p: CGPoint, in r: CGRect) -> Tile? {
    let x = p.x - r.minX
    let y = p.y - r.minY
    guard x >= 0, y >= 0, x <= r.width, y <= r.height else { return nil }
    let right = r.width - x
    let top = r.height - y
    guard min(x, right, y, top) <= 6 else { return nil }
    if min(x, right) <= 48 && min(y, top) <= 48 {
      if x < right { return y < top ? .sw : .nw }
      return y < top ? .se : .ne
    }
    if x <= 6 { return .left }
    if right <= 6 { return .right }
    return top <= 6 ? .fill : .bottom
  }
}

public func flip(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
  CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
}

// Accessibility coordinates increase downward. Keep the bottom edge visible
// when an app enforces a larger minimum height than the requested tile.
public func fittedOrigin(_ target: CGRect, actual: CGSize, bounds: CGRect) -> CGPoint {
  CGPoint(
    x: max(bounds.minX, min(target.minX, bounds.maxX - actual.width)),
    y: max(bounds.minY, min(target.minY, bounds.maxY - actual.height)))
}

// Only share an edge when the other window spans the same row or column.
public func linkedFrame(start s: CGRect, end e: CGRect, neighbor n: CGRect, gap: CGFloat = 0)
  -> CGRect?
{
  guard s.size != e.size else { return nil }
  var f = n
  if abs(s.minY - n.minY) < 2 && abs(s.maxY - n.maxY) < 2 {
    if abs(s.maxX + gap - n.minX) < 2 {
      f.origin.x = e.maxX + gap
      f.size.width = n.maxX - e.maxX - gap
    } else if abs(n.maxX + gap - s.minX) < 2 {
      f.size.width = e.minX - gap - n.minX
    }
  }
  if abs(s.minX - n.minX) < 2 && abs(s.maxX - n.maxX) < 2 {
    if abs(s.maxY + gap - n.minY) < 2 {
      f.origin.y = e.maxY + gap
      f.size.height = n.maxY - e.maxY - gap
    } else if abs(n.maxY + gap - s.minY) < 2 {
      f.size.height = e.minY - gap - n.minY
    }
  }
  return f != n && f.size.width > 0 && f.size.height > 0 ? f : nil
}

public func spaced(_ rect: CGRect, in bounds: CGRect, gap: CGFloat) -> CGRect {
  let outer = max(0, min(gap, rect.width / 3, rect.height / 3))
  let inside = outer / 2
  let l = rect.minX == bounds.minX ? outer : ceil(inside)
  let r = rect.maxX == bounds.maxX ? outer : floor(inside)
  let b = rect.minY == bounds.minY ? outer : ceil(inside)
  let t = rect.maxY == bounds.maxY ? outer : floor(inside)
  return CGRect(
    x: rect.minX + l, y: rect.minY + b, width: rect.width - l - r, height: rect.height - t - b)
}

public func transferred(_ rect: CGRect, from src: CGRect, to dest: CGRect) -> CGRect {
  var result = CGRect(
    x: dest.minX + ((rect.minX - src.minX) * dest.width / src.width).rounded(),
    y: dest.minY + ((rect.minY - src.minY) * dest.height / src.height).rounded(),
    width: min(dest.width, (rect.width * dest.width / src.width).rounded()),
    height: min(dest.height, (rect.height * dest.height / src.height).rounded()))
  result.origin = fittedOrigin(result, actual: result.size, bounds: dest)
  return result
}

extension Tile {
  public var opposite: Tile? {
    switch self {
    case .left: return .right
    case .right: return .left
    case .top: return .bottom
    case .bottom: return .top
    case .west: return .wideRight
    case .east: return .wideLeft
    case .wideLeft: return .east
    case .wideRight: return .west
    case .upper: return .lowerTwo
    case .lower: return .upperTwo
    case .upperTwo: return .lower
    case .lowerTwo: return .upper
    default: return nil
    }
  }
  public func cycled(_ step: Int) -> Tile {
    let options: [Tile]
    switch self {
    case .left: options = [.left, .west, .wideLeft, .restore]
    case .right: options = [.right, .east, .wideRight, .restore]
    case .top: options = [.top, .upper, .upperTwo, .restore]
    case .bottom: options = [.bottom, .lower, .lowerTwo, .restore]
    default: return self
    }
    return options[max(0, step) % 4]
  }
}

public struct Zone: Codable, Equatable {
  public var x, y, w, h: Int
  public init(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
    self.x = x
    self.y = y
    self.w = w
    self.h = h
  }
  public func frame(in b: CGRect) -> CGRect {
    func edge(_ v: Int, _ span: CGFloat) -> CGFloat { (span * CGFloat(v) / 100).rounded() }
    let l = edge(x, b.width)
    let t = edge(y, b.height)
    return CGRect(
      x: b.minX + l, y: b.minY + t, width: edge(x + w, b.width) - l,
      height: edge(y + h, b.height) - t)
  }
  public var valid: Bool {
    (0...90).contains(x) && (0...90).contains(y) && (10...100 - x).contains(w)
      && (10...100 - y).contains(h)
  }
  public static let starter = [Zone(0, 0, 65, 100), Zone(65, 0, 35, 50), Zone(65, 50, 35, 50)]
}
