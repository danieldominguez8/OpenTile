import AppKit
import Layout

/// On-screen geometry only. Never request a screenshot or inspect window titles.
struct VisibleWindow {
  let pid: pid_t
  let number: CGWindowID
  let rect: CGRect
  static func current() -> [VisibleWindow] {
    guard
      let list = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    else { return [] }
    return list.compactMap { item in
      guard item[kCGWindowLayer as String] as? Int == 0,
        let pid = item[kCGWindowOwnerPID as String] as? pid_t, pid != getpid(),
        let number = item[kCGWindowNumber as String] as? CGWindowID,
        let bounds = item[kCGWindowBounds as String] as? NSDictionary,
        let rect = CGRect(dictionaryRepresentation: bounds), rect.width >= 80, rect.height >= 48,
        (item[kCGWindowAlpha as String] as? Double ?? 1) > 0
      else { return nil }
      return VisibleWindow(pid: pid, number: number, rect: rect)
    }
  }
}
extension Window {
  var process: pid_t? {
    var pid: pid_t = 0
    return AXUIElementGetPid(element, &pid) == .success ? pid : nil
  }
  var eligible: Bool {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &v) == .success,
      v as? String == kAXStandardWindowSubrole,
      AXUIElementCopyAttributeValue(element, kAXMinimizedAttribute as CFString, &v) == .success,
      v as? Bool == false
    else { return false }
    return AXUIElementCopyAttributeValue(element, "AXFullScreen" as CFString, &v) != .success
      || v as? Bool != true
  }
}

/// One registration per tracked window. Removing the run-loop source ends delivery.
final class WatchedTile {
  let window: Window
  let identity: VisibleWindow
  let observer: AXObserver
  weak var owner: Controller?
  init?(window: Window, identity: VisibleWindow, owner: Controller) {
    self.window = window
    self.identity = identity
    self.owner = owner
    var created: AXObserver?
    guard
      AXObserverCreate(
        identity.pid,
        { _, element, event, context in
          guard let context else { return }
          let tile = Unmanaged<WatchedTile>.fromOpaque(context).takeUnretainedValue()
          guard CFEqual(element, tile.window.element) else { return }
          if event as String == kAXUIElementDestroyedNotification {
            tile.owner?.tileClosed(tile)
          } else {
            tile.owner?.watched.removeAll { $0 === tile }
          }
        }, &created) == .success, let created
    else { return nil }
    observer = created
    guard
      AXObserverAddNotification(
        created, window.element, kAXUIElementDestroyedNotification as CFString,
        Unmanaged.passUnretained(self).toOpaque()) == .success
    else { return nil }
    for name in [kAXMovedNotification, kAXResizedNotification, kAXWindowMiniaturizedNotification] {
      AXObserverAddNotification(
        created, window.element, name as CFString, Unmanaged.passUnretained(self).toOpaque())
    }
    CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
  }
  deinit {
    CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
  }
}

extension Controller {
  var savesSize: Bool { dragPreferences.bool(forKey: "rememberAppSize") }
  var fillsGap: Bool { dragPreferences.bool(forKey: "fillClosedTile") }
  @objc func resetSizeWrites() {
    sizeEpoch = UUID()
    pendingSizeRestores.removeAll()
  }
  @objc func resetNeighbors() {
    trackingEpoch = UUID()
    watched.removeAll()
    neighborSnapshot = nil
  }
  @objc func tileAppQuit(_ note: Notification) {
    guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    else { return }
    for tile in watched.filter({ $0.identity.pid == app.processIdentifier }) { tileClosed(tile) }
  }
  func trackPlacement(_ w: Window, requested: CGRect) {
    if !pendingSizeRestores.isEmpty, let pid = w.process { pendingSizeRestores[pid] = nil }
    guard fillsGap || savesSize, !CommandLine.arguments.contains("--command") else { return }
    watched.removeAll { CFEqual($0.window.element, w.element) }
    let epoch = trackingEpoch
    let sizeToken = sizeEpoch
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
      guard let self, AXIsProcessTrusted(),
        let r = w.frame, r == requested, w.eligible, let pid = w.process,
        let application = NSRunningApplication(processIdentifier: pid), !application.isHidden
      else { return }
      if self.savesSize, self.sizeEpoch == sizeToken, let id = application.bundleIdentifier {
        var sizes = self.dragPreferences.dictionary(forKey: "appSizes") ?? [:]
        sizes[id] = [r.width, r.height]
        self.dragPreferences.set(sizes, forKey: "appSizes")
      }
      guard self.fillsGap, epoch == self.trackingEpoch else { return }
      let matches = self.visibleInventory().filter { $0.pid == pid && $0.rect == r }
      guard matches.count == 1, let visible = matches.first else { return }
      self.watched.removeAll { CFEqual($0.window.element, w.element) }
      if let tile = WatchedTile(window: w, identity: visible, owner: self) {
        if self.watched.count >= 32 { self.watched.removeFirst() }
        self.watched.append(tile)
      }
    }
  }
  func rememberedSize(_ id: String) -> CGSize? {
    guard savesSize, let pair = dragPreferences.dictionary(forKey: "appSizes")?[id] as? [Double],
      pair.count == 2
    else { return nil }
    return CGSize(width: pair[0], height: pair[1])
  }
  func tileClosed(_ tile: WatchedTile) {
    guard let i = watched.firstIndex(where: { $0 === tile }) else { return }
    watched.remove(at: i)
    let epoch = trackingEpoch
    // A closing window can still be visible during the system animation.
    let old = tile.identity
    func recover(_ attempts: Int) {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
        guard let self, self.fillsGap, epoch == self.trackingEpoch, AXIsProcessTrusted(),
          NSEvent.pressedMouseButtons == 0, !self.trackingDrag, self.arrangingApps.isEmpty
        else { return }
        let visible = self.visibleInventory()
        if visible.contains(where: { $0.number == old.number }) {
          if attempts > 0 { recover(attempts - 1) }
          return
        }
        // Do not cover a replacement in the same slot or another arranged tile.
        guard !visible.contains(where: { $0.rect.contains(old.rect) }),
          !self.watched.contains(where: { candidate in
            !candidate.identity.rect.intersection(old.rect).isEmpty
              && visible.contains(where: {
                $0.number == candidate.identity.number && $0.rect == candidate.identity.rect
              })
          })
        else { return }
        guard let screen = self.screenFor(old.rect) else { return }
        let bounds = convert(screen.visibleFrame)
        let possible = self.watched.compactMap { peer -> (WatchedTile, CGRect)? in
          let live = peer.identity
          guard let union = Neighbors.join(live.rect, old.rect, in: bounds, gap: self.gap),
            visible.contains(where: {
              $0.number == live.number && $0.pid == live.pid && $0.rect == live.rect
            }),
            peer.window.frame == live.rect, peer.window.eligible
          else { return nil }
          return (peer, union)
        }
        guard possible.count == 1, let (peer, union) = possible.first else { return }
        self.commitPlacement(union, on: screen, window: peer.window, original: peer.identity.rect)
      }
    }
    recover(6)
  }

  func alignNeighbor(current: CGRect, point: CGPoint, shift: Bool, releasing: Bool)
    -> DragPlacement?
  {
    guard dragPreferences.bool(forKey: "neighborSnap"), !(shift && shiftMode != .off),
      let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }),
      dragRegions.region(at: point, in: screen.frame) == nil, let (window, _, _) = drag,
      let pid = window.process
    else { return nil }
    let now = ProcessInfo.processInfo.systemUptime
    if neighborSnapshot == nil || releasing || now - lastNeighborSample >= 0.12 {
      lastNeighborSample = now
      neighborSnapshot = visibleInventory().filter { $0.pid != pid || $0.rect != current }
    }
    guard
      let r = Neighbors.align(
        current, with: (neighborSnapshot ?? []).map(\.rect), in: convert(screen.visibleFrame),
        gap: gap)
    else { return nil }
    return DragPlacement(destination: nil, screen: screen, frame: r)
  }
}
