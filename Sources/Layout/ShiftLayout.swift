import CoreGraphics
import Foundation

/// The editor and overlay use top-left coordinates. Cuts are stored in 600ths
/// so both exact thirds and whole percentages survive resizing and relaunch.
public struct ShiftLayout: Equatable {
  public enum Preset: String, CaseIterable, Codable {
    case quarters, columns, rows, thirds, threeRows, sixths, mainLeft, mainRight

    public var count: Int {
      switch self {
      case .quarters: return 4
      case .columns, .rows: return 2
      case .thirds, .threeRows, .mainLeft, .mainRight: return 3
      case .sixths: return 6
      }
    }

    fileprivate var defaults: [(Divider, Int)] {
      switch self {
      case .quarters, .mainLeft, .mainRight: return [(.vertical, 300), (.horizontal, 300)]
      case .columns: return [(.vertical, 300)]
      case .rows: return [(.horizontal, 300)]
      case .thirds: return [(.vertical, 200), (.secondVertical, 400)]
      case .threeRows: return [(.horizontal, 200), (.secondHorizontal, 400)]
      case .sixths: return [(.vertical, 200), (.secondVertical, 400), (.horizontal, 300)]
      }
    }
  }

  public enum Divider: Hashable {
    case vertical, secondVertical, horizontal, secondHorizontal

    public var isVertical: Bool { self == .vertical || self == .secondVertical }
  }

  private struct Saved: Codable, Equatable {
    let preset: Preset
    var cuts: [Int]
  }

  private var saved: Saved
  public var preset: Preset { saved.preset }
  public var dividers: [Divider] { preset.defaults.map(\.0) }

  public init(_ preset: Preset = .quarters) {
    saved = Saved(preset: preset, cuts: preset.defaults.map(\.1))
  }

  public init(data: Data?) {
    self.init()
    guard let data, data.count < 4096,
      let value = try? JSONDecoder().decode(Saved.self, from: data),
      value.cuts.count == value.preset.defaults.count
    else { return }
    var previous = [Bool: Int]()
    for ((divider, _), cut) in zip(value.preset.defaults, value.cuts) {
      guard (90...510).contains(cut), cut - previous[divider.isVertical, default: 0] >= 90
      else { return }
      previous[divider.isVertical] = cut
    }
    saved = value
  }

  public var data: Data { (try? JSONEncoder().encode(saved)) ?? Data() }

  public func fraction(_ divider: Divider) -> CGFloat {
    guard let i = dividers.firstIndex(of: divider) else { return 0 }
    return CGFloat(saved.cuts[i]) / 600
  }

  public mutating func move(_ divider: Divider, to fraction: CGFloat) {
    guard fraction.isFinite, let i = dividers.firstIndex(of: divider) else { return }
    let requested = Int((min(1, max(0, fraction)) * 600).rounded())
    let range = limits(for: divider, index: i)
    saved.cuts[i] = min(range.upperBound, max(range.lowerBound, requested))
  }

  public func percentageRange(for divider: Divider) -> ClosedRange<Int> {
    guard let index = dividers.firstIndex(of: divider) else { return 0...0 }
    let limits = limits(for: divider, index: index)
    return ((limits.lowerBound + 3) / 6)...((limits.upperBound + 3) / 6)
  }

  public func percentage(_ divider: Divider) -> Int {
    guard let i = dividers.firstIndex(of: divider) else { return 0 }
    return (saved.cuts[i] + 3) / 6
  }

  private func limits(for divider: Divider, index i: Int) -> ClosedRange<Int> {
    var lower = 90
    var upper = 510
    for (j, other) in dividers.enumerated() where divider.isVertical == other.isVertical {
      if j < i { lower = saved.cuts[j] + 90 }
      if j > i { upper = saved.cuts[j] - 90 }
    }
    return lower...upper
  }

  /// The horizontal separator of an asymmetric layout spans only its split column.
  public func span(_ divider: Divider) -> ClosedRange<CGFloat> {
    if !divider.isVertical {
      if preset == .mainLeft { return fraction(.vertical)...1 }
      if preset == .mainRight { return 0...fraction(.vertical) }
    }
    return 0...1
  }

  public func handlePosition(_ divider: Divider) -> CGFloat {
    let interval = span(divider)
    // Keep the handle in the widest uninterrupted part of the divider.
    let crossings = dividers.filter { $0.isVertical != divider.isVertical }
      .map(fraction).filter { interval.contains($0) }.sorted()
    var start = interval.lowerBound
    var widest: CGFloat = 0
    var center = start
    for end in crossings + [interval.upperBound] {
      let width = end - start
      if width > widest || (!divider.isVertical && width == widest) {
        center = (start + end) / 2
        widest = width
      }
      start = end
    }
    return center
  }

  /// Targets are in AX coordinates, in reading order. Compute shared cuts once
  /// and use the same pixel rounding and gap orientation as the tile commands.
  public func frames(in bounds: CGRect, gap: CGFloat = 0) -> [CGRect] {
    guard !bounds.isEmpty else { return [] }
    let local = CGRect(origin: .zero, size: bounds.size)
    var xs = [CGFloat.zero]
    var ys = [CGFloat.zero]
    for (divider, cut) in zip(dividers, saved.cuts) {
      if divider.isVertical {
        xs.append(floor(local.width * CGFloat(cut) / 600))
      } else {
        ys.append(ceil(local.height * CGFloat(cut) / 600))
      }
    }
    xs.append(local.width)
    ys.append(local.height)
    var frames: [CGRect] = []
    for row in 0..<(ys.count - 1) {
      for column in 0..<(xs.count - 1) {
        let fullHeight =
          (preset == .mainLeft && column == 0)
          || (preset == .mainRight && column == 1)
        if fullHeight && row > 0 { continue }
        let rect = CGRect(
          x: xs[column], y: ys[row], width: xs[column + 1] - xs[column],
          height: fullHeight ? local.height : ys[row + 1] - ys[row])
        let appKit = flip(rect, primaryHeight: local.height)
        let target = flip(spaced(appKit, in: local, gap: gap), primaryHeight: local.height)
        frames.append(target.offsetBy(dx: bounds.minX, dy: bounds.minY))
      }
    }
    return frames
  }

  /// The caller picks the physical display first. Menu bar and Dock positions
  /// then land in the nearest cell. Window spacing never creates dead strips.
  public func index(at pointer: CGPoint, in visible: CGRect) -> Int? {
    guard !visible.isEmpty, pointer.x.isFinite, pointer.y.isFinite else { return nil }
    let local = CGRect(origin: .zero, size: visible.size)
    let point = CGPoint(
      x: min(local.width.nextDown, max(0, pointer.x - visible.minX)),
      y: min(local.height.nextDown, max(0, visible.maxY - pointer.y)))
    return frames(in: local).firstIndex { $0.contains(point) }
  }
}
