import Cocoa
import Layout

struct Slot: Codable {
  let app: String
  let ordinal: Int
  let display: UInt32
  let relative: CGRect
}

extension NSScreen {
  var number: UInt32 {
    (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
  }
}

extension Controller {
  func windows(only: pid_t? = nil, includeOffscreen: Bool = false) -> [(Slot, Window)] {
    var result: [(Slot, Window)] = []
    for app in NSWorkspace.shared.runningApplications
    where (only == nil || only == app.processIdentifier) && app.activationPolicy == .regular
      && !app.isHidden
    {
      guard let id = app.bundleIdentifier, app.processIdentifier != getpid() else { continue }
      let ax = AXUIElementCreateApplication(app.processIdentifier)
      AXUIElementSetMessagingTimeout(ax, 0.25)
      var value: CFTypeRef?
      guard AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &value) == .success,
        let list = value as? [AXUIElement]
      else { continue }
      for element in list {
        func attribute(_ key: String) -> AnyObject? {
          var v: CFTypeRef?
          AXUIElementCopyAttributeValue(element, key as CFString, &v)
          return v
        }
        let window = Window(element: element)
        guard attribute(kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
          attribute(kAXMinimizedAttribute) as? Bool != true,
          attribute("AXFullScreen") as? Bool != true,
          let r = window.frame, let screen = screenFor(r),
          !r.isEmpty, includeOffscreen || convert(screen.visibleFrame).intersects(r)
        else { continue }
        let b = convert(screen.visibleFrame)
        let rel = CGRect(
          x: (r.minX - b.minX) / b.width, y: (r.minY - b.minY) / b.height, width: r.width / b.width,
          height: r.height / b.height)
        result.append(
          (
            Slot(
              app: id, ordinal: result.filter { $0.0.app == id }.count, display: screen.number,
              relative: rel), window
          ))
      }
    }
    return result
  }

  func restoreWorkspace(_ slots: [Slot]) -> Int {
    interruptComposition()
    let available = windows()
    var plans: [Placement] = []
    for slot in slots {
      guard
        let (_, w) = available.first(where: { $0.0.app == slot.app && $0.0.ordinal == slot.ordinal }
        ),
        let screen = NSScreen.screens.first(where: { $0.number == slot.display })
          ?? NSScreen.screens.first,
        let original = w.frame
      else { continue }
      let b = convert(screen.visibleFrame)
      let r = slot.relative
      let target = CGRect(
        x: b.minX + (r.minX * b.width).rounded(), y: b.minY + (r.minY * b.height).rounded(),
        width: (r.width * b.width).rounded(), height: (r.height * b.height).rounded())
      if !original.isEmpty { plans.append(Placement(w, screen, Arrange.fit(target, in: b))) }
    }
    return place(plans)
  }

  func remember(_ w: Window, _ rect: CGRect) {
    guard !history.contains(where: { CFEqual($0.0.element, w.element) }) else { return }
    if history.count >= 100 { history.removeFirst() }
    history.append((w, rect))
  }

  func resizeNeighbors(_ w: Window, _ start: CGRect) {
    guard UserDefaults.standard.bool(forKey: "linked"), let end = w.frame, start.size != end.size,
      history.contains(where: { CFEqual($0.0.element, w.element) }), let screen = screenFor(start)
    else { return }
    let bounds = convert(screen.visibleFrame)
    var group = [(w, start)]
    for (neighbor, _) in history where !CFEqual(neighbor.element, w.element) {
      guard let other = neighbor.frame,
        let target = linkedFrame(start: start, end: end, neighbor: other, gap: gap),
        bounds.contains(target)
      else { continue }
      trackPlacement(neighbor, requested: target)
      group.append((neighbor, other))
      neighbor.move(target, within: bounds)
    }
    if group.count > 1 {
      trackPlacement(w, requested: end)
      record(group)
    }
  }
}
