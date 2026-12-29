import CoreGraphics
import Foundation

/// A trigger is measured from the physical display boundary in AppKit points.
/// The top and bottom edges are each split into thirds. The original `top`
/// and `bottom` keys represent the center segments.
public enum DragRegion: String, CaseIterable, Sendable {
  case topLeft, top, topRight, left, right, bottomLeft, bottom, bottomRight

  public static let depthRange = 2...32
  public static let defaultDepth = 6

  public var defaultTile: Tile {
    switch self {
    case .topLeft: return .wideLeft
    case .top: return .fill
    case .topRight: return .wideRight
    case .left: return .left
    case .right: return .right
    case .bottomLeft: return .west
    case .bottom: return .centerColumn
    case .bottomRight: return .east
    }
  }
}

public enum DragDestination: Hashable {
  case off
  case tile(Tile)
  /// Studio numbers are one-based, in the same order as the picker.
  case zone(Int)

  public var key: String {
    switch self {
    case .off: return "off"
    case .tile(let tile): return tile.slug
    case .zone(let index): return "zone\(index)"
    }
  }

  public static let choices: [Self] =
    [.off]
    + Tile.allCases.filter { $0 != .restore }.map(Self.tile)
    + (1...3).map(Self.zone)

  /// Resolve once in top-left AX coordinates, preserving the existing rounding
  /// for built-in tiles (bottom-left) and Studio zones (top-left).
  public func frame(in bounds: CGRect, original: CGRect, zones: [Zone], gap: CGFloat) -> CGRect? {
    guard !bounds.isEmpty else { return nil }
    switch self {
    case .off: return nil
    case .tile(.center):
      let centered = CGRect(
        x: floor(bounds.midX - original.width / 2), y: floor(bounds.midY - original.height / 2),
        width: original.width, height: original.height)
      return CGRect(
        origin: fittedOrigin(centered, actual: original.size, bounds: bounds), size: original.size)
    case .tile(let tile):
      let local = CGRect(origin: .zero, size: bounds.size)
      guard let target = tile.frame(in: local) else { return nil }
      let result = flip(spaced(target, in: local, gap: gap), primaryHeight: bounds.height)
      return result.offsetBy(dx: bounds.minX, dy: bounds.minY)
    case .zone(let number):
      guard (1...3).contains(number), zones.indices.contains(number - 1), zones[number - 1].valid
      else { return nil }
      return spaced(zones[number - 1].frame(in: bounds), in: bounds, gap: gap)
    }
  }
}

public struct DragRegions: Equatable {
  private struct Rule: Codable, Equatable {
    let action: String
    let size: Int?

    init(action: String, size: Int) {
      self.action = action
      self.size = size
    }

    // Invalid entries and individual fields must not discard other saved rules.
    init(from decoder: Decoder) throws {
      let fields = try? decoder.container(keyedBy: CodingKeys.self)
      action = (try? fields?.decode(String.self, forKey: .action)) ?? ""
      size = try? fields?.decode(Int.self, forKey: .size)
    }
  }
  private var overrides: [String: Rule] = [:]

  public init(raw: String = "") {
    for (name, rule) in Self.rules(raw) {
      guard let region = DragRegion(rawValue: name) else { continue }
      if let destination = DragDestination.choices.first(where: { $0.key == rule.action }) {
        self[region] = destination
      }
      if let size = rule.size { setDepth(size, for: region) }
    }
  }

  /// v1 wrote the old action even for a size-only edit. Carry custom actions
  /// forward, but never treat the old corner reach as an edge depth.
  public init(legacyRaw: String) {
    let rules = Self.rules(legacyRaw)
    let oldDefaults: [DragRegion: Tile] = [
      .topLeft: .nw, .top: .fill, .topRight: .ne, .left: .left, .right: .right,
      .bottomLeft: .sw, .bottom: .bottom, .bottomRight: .se,
    ]
    for (region, oldDefault) in oldDefaults {
      if let action = rules[region.rawValue]?.action, action != oldDefault.slug,
        let choice = DragDestination.choices.first(where: { $0.key == action })
      {
        self[region] = choice
      }
      let edge: DragRegion
      switch region {
      case .topLeft, .top, .topRight: edge = .top
      case .bottomLeft, .bottom, .bottomRight: edge = .bottom
      case .left, .right: edge = region
      }
      if let size = rules[edge.rawValue]?.size { setDepth(size, for: region) }
    }
  }

  private static func rules(_ raw: String) -> [String: Rule] {
    (try? JSONDecoder().decode([String: Rule].self, from: Data(raw.utf8))) ?? [:]
  }

  public var raw: String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return String(decoding: (try? encoder.encode(overrides)) ?? Data(), as: UTF8.self)
  }
  public subscript(region: DragRegion) -> DragDestination {
    get {
      guard let key = overrides[region.rawValue]?.action,
        let action = DragDestination.choices.first(where: { $0.key == key })
      else { return .tile(region.defaultTile) }
      return action
    }
    set {
      guard DragDestination.choices.contains(newValue) else { return }
      update(region, action: newValue, size: depth(for: region))
    }
  }
  public func depth(for region: DragRegion) -> Int {
    overrides[region.rawValue]?.size ?? DragRegion.defaultDepth
  }
  public mutating func setDepth(_ size: Int, for region: DragRegion) {
    let limits = DragRegion.depthRange
    update(region, action: self[region], size: min(limits.upperBound, max(limits.lowerBound, size)))
  }
  public mutating func reset(_ region: DragRegion) { overrides[region.rawValue] = nil }

  private mutating func update(_ region: DragRegion, action: DragDestination, size: Int) {
    if action == .tile(region.defaultTile) && size == DragRegion.defaultDepth {
      reset(region)
    } else {
      overrides[region.rawValue] = Rule(action: action.key, size: size)
    }
  }

  public static func display(at point: CGPoint, in frames: [CGRect]) -> Int? {
    // Half-open bounds decide shared seams; a closed fallback catches the outermost pixel.
    frames.firstIndex(where: { $0.contains(point) })
      ?? frames.firstIndex(where: { $0.includesBoundary(point) })
  }

  public func region(at p: CGPoint, in screen: CGRect) -> DragRegion? {
    guard screen.includesBoundary(p) else { return nil }
    let left = p.x - screen.minX
    let right = screen.maxX - p.x
    let top = screen.maxY - p.y
    let bottom = p.y - screen.minY
    // Compare in display coordinates so a fractional seam belongs to the
    // segment on its right, even on a display with a negative origin.
    let segment: DragRegion
    if p.x < screen.minX + screen.width / 3 {
      segment = top < bottom ? .topLeft : .bottomLeft
    } else if p.x < screen.minX + 2 * screen.width / 3 {
      segment = top < bottom ? .top : .bottom
    } else {
      segment = top < bottom ? .topRight : .bottomRight
    }
    // Even a disabled segment owns the overlap with a side. Outside the
    // horizontal strips, each side has the same action along its whole height.
    if min(top, bottom) <= min(CGFloat(depth(for: segment)), screen.height / 4) { return segment }
    let side: DragRegion = left < right ? .left : .right
    return min(left, right) <= min(CGFloat(depth(for: side)), screen.width / 4) ? side : nil
  }

  public func hit(at point: CGPoint, in bounds: CGRect) -> DragDestination? {
    guard let r = region(at: point, in: bounds) else { return nil }
    let target = self[r]
    return target == .off ? nil : target
  }
}

extension CGRect {
  fileprivate func includesBoundary(_ point: CGPoint) -> Bool {
    !isEmpty && point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
  }
}
