import CoreGraphics
import Foundation

/// All inputs use top-left Accessibility coordinates, in points.
public enum Neighbors {
  public static func align(_ frame: CGRect, with peers: [CGRect], in bounds: CGRect, gap: CGFloat)
    -> CGRect?
  {
    guard !frame.isEmpty, frame.width <= bounds.width, frame.height <= bounds.height else {
      return nil
    }
    var best: CGRect?
    var distance: CGFloat = 13
    func consider(_ dx: CGFloat, _ dy: CGFloat) {
      let r = frame.offsetBy(dx: dx, dy: dy)
      let d = abs(dx) + abs(dy)
      guard d < distance, d <= 12, bounds.contains(r) else { return }
      best = r
      distance = d
    }
    for other in peers where bounds.contains(other) && !other.isEmpty {
      if min(frame.maxY, other.maxY) - max(frame.minY, other.minY) >= 32 {
        consider(other.maxX + gap - frame.minX, 0)
        consider(other.minX - gap - frame.maxX, 0)
      }
      if min(frame.maxX, other.maxX) - max(frame.minX, other.minX) >= 32 {
        consider(0, other.maxY + gap - frame.minY)
        consider(0, other.minY - gap - frame.maxY)
      }
    }
    return best
  }

  public static func join(_ a: CGRect, _ b: CGRect, in bounds: CGRect, gap: CGFloat) -> CGRect? {
    guard !a.isEmpty, !b.isEmpty, bounds.contains(a), bounds.contains(b), a.intersection(b).isEmpty
    else { return nil }
    let row =
      a.minY == b.minY && a.height == b.height && max(a.minX, b.minX) - min(a.maxX, b.maxX) == gap
    let column =
      a.minX == b.minX && a.width == b.width && max(a.minY, b.minY) - min(a.maxY, b.maxY) == gap
    return row || column ? a.union(b) : nil
  }

  public static func restore(size: CGSize, frame: CGRect, bounds: CGRect) -> CGRect? {
    guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0,
      !bounds.isEmpty
    else { return nil }
    return Arrange.fit(CGRect(origin: frame.origin, size: size), in: bounds)
  }
}
