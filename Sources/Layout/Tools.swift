import CoreGraphics
import Foundation

extension Tile: Codable {
  public var slug: String {
    switch self {
    case .left: return "left"
    case .right: return "right"
    case .top: return "top"
    case .bottom: return "bottom"
    case .center: return "center"
    default: return rawValue.lowercased().replacingOccurrences(of: " ", with: "-")
    }
  }
}

public struct TileMenuOrder: Codable, Equatable {
  public private(set) var favorites: [Tile] = []
  public private(set) var hidden: [Tile] = []
  public var visible: [Tile] { Tile.allCases.filter { !hidden.contains($0) } }
  public init(raw: String = "") {
    if let value = try? JSONDecoder().decode(Self.self, from: Data(raw.utf8)),
      Set(value.favorites).count == value.favorites.count,
      Set(value.hidden).count == value.hidden.count,
      Set(value.hidden).isDisjoint(with: value.favorites)
    {
      self = value
    }
  }
  public var raw: String {
    String(decoding: (try? JSONEncoder().encode(self)) ?? Data(), as: UTF8.self)
  }
  public mutating func pin(_ tile: Tile) {
    hidden.removeAll { $0 == tile }
    if favorites.contains(tile) {
      favorites.removeAll { $0 == tile }
    } else {
      favorites.append(tile)
    }
  }
  public mutating func hide(_ tile: Tile) {
    favorites.removeAll { $0 == tile }
    if hidden.contains(tile) { hidden.removeAll { $0 == tile } } else { hidden.append(tile) }
  }
  public mutating func shift(_ tile: Tile, by offset: Int) {
    if let i = favorites.firstIndex(of: tile), favorites.indices.contains(i + offset) {
      favorites.swapAt(i, i + offset)
    }
  }
}

public enum SplitStyle: String, CaseIterable, Codable {
  case columns = "Columns"
  case rows = "Rows"
  case grid = "Grid"
  case main = "Main + stack"
  case custom = "Custom zones"
}

public struct Composition: Codable, Equatable {
  public var name: String
  public var style: SplitStyle
  public var apps: [String]
  public var zones: [Zone]
  public init(name: String, style: SplitStyle, apps: [String], zones: [Zone] = Zone.starter) {
    self.name = name
    self.style = style
    self.apps = apps
    self.zones = zones
  }
  public var valid: Bool {
    Command.validName(name) && (2...6).contains(apps.count) && apps.count == Set(apps).count
      && apps.allSatisfy {
        !$0.isEmpty && $0.range(of: "[^A-Za-z0-9._-]", options: .regularExpression) == nil
      } && (style != .custom || (apps.count <= 3 && zones.count == 3 && zones.allSatisfy(\.valid)))
  }
}

public enum Command: Equatable {
  case tile(Tile)
  case workspace(String)
  case compose(String)
  case split(SplitStyle)
  case rescue, gather, rotate, teleport, fill
  public static func validName(_ name: String) -> Bool {
    !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && name.rangeOfCharacter(from: .controlCharacters) == nil
  }
  public static func parse(_ args: [String]) -> Self? {
    if args.count == 2 && args[1].isEmpty { return parse([args[0]]) }
    if args.count == 2, validName(args[1]) {
      switch args[0] {
      case "workspace": return .workspace(args[1])
      case "compose": return .compose(args[1])
      case "split":
        return [
          "columns": .split(.columns), "rows": .split(.rows), "grid": .split(.grid),
          "main": .split(.main),
        ][args[1]]
      default: return nil
      }
    }
    guard args.count == 1 else { return nil }
    switch args[0] {
    case "gather": return .gather
    case "rotate": return .rotate
    case "teleport": return .teleport
    case "rescue": return .rescue
    case "fill": return .fill
    default: return Tile.allCases.first { $0.slug == args[0] }.map { .tile($0) }
    }
  }
}

// All coordinates in these functions use the AX top-left origin.
public enum Arrange {
  public static func fit(_ r: CGRect, in b: CGRect) -> CGRect {
    guard !r.isEmpty, !b.isEmpty else { return .zero }
    let size = CGSize(width: min(b.width, r.width), height: min(b.height, r.height))
    return CGRect(origin: fittedOrigin(r, actual: size, bounds: b), size: size)
  }
  public static func lost(_ r: CGRect, on displays: [CGRect]) -> Bool {
    guard !r.isEmpty, !displays.isEmpty else { return false }
    let bar = CGRect(x: r.minX, y: r.minY, width: r.width, height: min(30, r.height))
    return !displays.contains { b in
      let intersection = b.intersection(bar)
      return !intersection.isNull && intersection.width >= min(72, bar.width)
        && intersection.height >= min(12, bar.height)
    }
  }
  public static func drag(_ start: CGRect, dx: CGFloat, dy: CGFloat, resizing: Bool) -> CGRect {
    if !resizing { return start.offsetBy(dx: dx, dy: -dy) }
    return CGRect(
      origin: start.origin,
      size: CGSize(width: max(120, start.width + dx), height: max(80, start.height - dy)))
  }
  public static func split(_ n: Int, in b: CGRect, style: SplitStyle, zones: [Zone] = Zone.starter)
    -> [CGRect]
  {
    guard (1...256).contains(n), !b.isEmpty else { return [] }
    if style == .custom {
      return n <= zones.count && zones.allSatisfy(\.valid)
        ? zones.prefix(n).map { $0.frame(in: b) } : []
    }
    if style == .main && n > 1 {
      let (first, rest) = b.divided(atDistance: floor(b.width * 0.65), from: .minXEdge)
      return [first] + split(n - 1, in: rest, style: .rows)
    }
    let cols = style == .rows ? 1 : (style == .grid ? Int(ceil(sqrt(Double(n)))) : n)
    let rows = (n + cols - 1) / cols
    return (0..<n).map { i in
      let row = i / cols
      let column = i % cols
      let count = min(cols, n - row * cols)
      func x(_ step: Int) -> CGFloat { floor(CGFloat(step) * b.width / CGFloat(count)) }
      func y(_ step: Int) -> CGFloat { floor(CGFloat(step) * b.height / CGFloat(rows)) }
      return CGRect(
        x: b.minX + x(column), y: b.minY + y(row), width: x(column + 1) - x(column),
        height: y(row + 1) - y(row))
    }
  }

  // For each pair of horizontal limits, scan the free vertical intervals.
  public static func empty(in bounds: CGRect, avoiding others: [CGRect], gap: CGFloat = 0)
    -> CGRect?
  {
    guard !bounds.isEmpty else { return nil }
    let obstacles = others.map { bounds.intersection($0) }.filter { !$0.isEmpty }.sorted {
      $0.minY < $1.minY
    }
    let edges = Set([bounds.minX, bounds.maxX] + obstacles.flatMap { [$0.minX, $0.maxX] }).sorted()
    var best: CGRect?
    var area: CGFloat = 0
    for (i, x) in edges.enumerated() {
      for end in edges.dropFirst(i + 1) {
        var y = bounds.minY
        func check(_ bottom: CGFloat) {
          let candidate = (end - x) * (bottom - y)
          if candidate > area {
            let free = CGRect(x: x, y: y, width: end - x, height: bottom - y)
            let usable = spaced(free, in: bounds, gap: gap)
            guard usable.width >= 120, usable.height >= 80 else { return }
            area = candidate
            best = free
          }
        }
        for r in obstacles where r.minX < end && r.maxX > x {
          check(r.minY)
          y = max(y, r.maxY)
          if y >= bounds.maxY { break }
        }
        check(bounds.maxY)
      }
    }
    return best
  }
}
