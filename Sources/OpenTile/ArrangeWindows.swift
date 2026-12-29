import Cocoa
import Layout

struct Placement {
  let window: Window
  let screen: NSScreen
  let target: CGRect
  init(_ w: Window, _ s: NSScreen, _ t: CGRect) {
    window = w
    screen = s
    target = t
  }
}

extension Controller {
  var pointerDisplay: NSScreen? {
    NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
  }
  func safeRestore(_ window: Window, _ frame: CGRect) {
    watched.removeAll { CFEqual($0.window.element, window.element) }
    if Arrange.lost(frame, on: NSScreen.screens.map { convert($0.visibleFrame) }),
      let screen = pointerDisplay
    {
      let bounds = convert(screen.visibleFrame)
      window.move(Arrange.fit(frame, in: bounds), within: bounds)
    } else {
      window.move(frame)
    }
  }

  // Capture the actual frames before the transaction. One undo reverses the changed windows.
  @discardableResult func place(_ targets: [Placement]) -> Int {
    if CommandLine.arguments.dropFirst().first == "--command" { commandTargets = targets }
    var original: [(Window, CGRect)] = []
    var exact = 0
    for request in targets {
      let w = request.window
      let r = request.target
      guard !r.isEmpty, NSScreen.screens.contains(request.screen), let before = w.frame else {
        continue
      }
      if r != before { w.move(r, within: convert(request.screen.visibleFrame)) }
      guard let after = w.frame else { continue }
      if after != before {
        original.append((w, before))
        remember(w, before)
      }
      trackPlacement(w, requested: r)
      if after == r { exact += 1 }
    }
    record(original)
    if !original.isEmpty { snapFeedback() }
    return exact
  }
  func snapFeedback() {
    if prefs.bool(forKey: "snapSound") { NSSound(named: "Tink")?.play() }
  }
  func split(
    _ selected: [Window], on screen: NSScreen, style: SplitStyle, zones: [Zone] = Zone.starter
  ) -> [Placement] {
    let b = convert(screen.visibleFrame)
    let frames = Arrange.split(selected.count, in: b, style: style, zones: zones)
    return zip(selected, frames).map { Placement($0.0, screen, spaced($0.1, in: b, gap: gap)) }
  }
  func rescueTargets(_ destination: NSScreen) -> [Placement] {
    let displays = NSScreen.screens.map { convert($0.visibleFrame) }
    let b = convert(destination.visibleFrame)
    return windows(includeOffscreen: true).compactMap { _, w in
      guard let r = w.frame, Arrange.lost(r, on: displays) else { return nil }
      return Placement(w, destination, Arrange.fit(r, in: b))
    }
  }
  func vacant(_ w: Window) -> Placement? {
    guard let frame = w.frame, let s = screenFor(frame) else { return nil }
    let b = convert(s.visibleFrame)
    let used = windows().compactMap { _, other in
      CFEqual(w.element, other.element) ? nil : other.frame
    }
    guard let free = Arrange.empty(in: b, avoiding: used, gap: gap)
    else { return nil }
    return Placement(w, s, spaced(free, in: b, gap: gap))
  }
  func send(_ windows: [Window], to destination: NSScreen, rotate: Bool = false) -> [Placement] {
    let screens = NSScreen.screens.sorted {
      ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY)
    }
    return windows.compactMap { w in
      guard let r = w.frame, let s = screenFor(r), let i = screens.firstIndex(of: s) else {
        return nil
      }
      let target = rotate ? screens[(i + 1) % screens.count] : destination
      guard target != s else { return nil }
      return Placement(
        w, target, transferred(r, from: convert(s.visibleFrame), to: convert(target.visibleFrame)))
    }
  }
  func batch(_ command: Command, active: Window?, destination: NSScreen) -> [Placement] {
    switch command {
    case .rescue: return rescueTargets(destination)
    case .gather, .rotate:
      return send(windows().map { $0.1 }, to: destination, rotate: command == .rotate)
    case .teleport: return active.map { send([$0], to: destination) } ?? []
    case .fill: return active.flatMap { vacant($0) }.map { [$0] } ?? []
    case .split(let style):
      let selected = windows().filter { $0.0.display == destination.number }.map { $0.1 }
      return split(selected, on: destination, style: style)
    default: return []
    }
  }
  func previewStyle() {
    let colors: [NSColor] = [
      .controlAccentColor, .systemBlue, .systemTeal, .systemOrange, .systemPurple,
    ]
    let i = prefs.integer(forKey: "previewColor")
    let alpha = prefs.object(forKey: "previewOpacity") as? Double ?? 0.28
    preview.backgroundColor = colors[colors.indices.contains(i) ? i : 0].withAlphaComponent(
      max(0.1, min(0.7, alpha)))
  }
  func placementMessage(_ count: Int, _ total: Int) -> String {
    if total == 0 { return tr("No matching windows or free space.") }
    return tr("Placed exactly") + " \(count) / \(total)"
      + (count < total ? " · " + tr("Some apps limit resizing.") : "")
  }
  func quick(_ command: Command) {
    cancelDrag()
    interruptComposition()
    let w = column.isShown || panel?.isVisible == true ? captured : Window()
    column.close()
    panel?.close()
    guard let s = pointerDisplay else { return }
    let targets = batch(command, active: w, destination: s)
    let count = place(targets)
    if targets.isEmpty || count != targets.count {
      let notice = NSAlert()
      notice.messageText = placementMessage(count, targets.count)
      NSApp.activate(ignoringOtherApps: true)
      notice.runModal()
    }
  }
}
