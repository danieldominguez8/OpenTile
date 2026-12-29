import Cocoa
import Layout
import SwiftUI

let prefs = UserDefaults.standard
func savedZones(from store: UserDefaults = prefs) -> [Zone] {
  guard let data = store.data(forKey: "zones"),
    let zones = try? JSONDecoder().decode([Zone].self, from: data), zones.count == 3,
    zones.allSatisfy({ $0.valid })
  else { return Zone.starter }
  return zones
}
func connectedDisplays() -> String {
  NSScreen.screens.map { String($0.number) }.sorted().joined(separator: "-")
}

extension Controller {
  func setupAutomation() {
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(launched(_:)), name: NSWorkspace.didLaunchApplicationNotification,
      object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(displaysChanged),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    displayKey = connectedDisplays()
  }
  @objc func launched(_ note: Notification) {
    guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
      let id = app.bundleIdentifier, !arrangingApps.contains(id),
      prefs.string(forKey: "rule." + id) != nil || rememberedSize(id) != nil
    else { return }
    let pid = app.processIdentifier
    let token = UUID()
    pendingSizeRestores[pid] = token
    func arrange(_ attempts: Int) {
      guard pendingSizeRestores[pid] == token else { return }
      var retrying = false
      defer { if !retrying && pendingSizeRestores[pid] == token { pendingSizeRestores[pid] = nil } }
      if let start = prefs.object(forKey: "composerLaunch." + id) as? Date,
        let launched = app.launchDate, ComposerLaunch.covers(start: start, launch: launched)
      {
        return
      }
      guard !arrangingApps.contains(id), !app.isTerminated, AXIsProcessTrusted(),
        prefs.string(forKey: "rule." + id) != nil || rememberedSize(id) != nil
      else { return }
      if let window = windows(only: app.processIdentifier).first?.1, let frame = window.frame,
        let screen = screenFor(frame)
      {
        if let key = prefs.string(forKey: "rule." + id), let tile = Tile(rawValue: key) {
          apply(tile, screen, window, frame)
        } else if let size = rememberedSize(id),
          let target = Neighbors.restore(
            size: size, frame: frame, bounds: convert(screen.visibleFrame)), target != frame
        {
          record([(window, frame)])
          remember(window, frame)
          window.move(target, within: convert(screen.visibleFrame))
        }
      } else if attempts > 0 {
        retrying = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { arrange(attempts - 1) }
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { arrange(6) }
  }
  @objc func displaysChanged() {
    resetNeighbors()
    clearFocus()
    cancelDrag()
    interruptComposition()
    NSObject.cancelPreviousPerformRequests(
      withTarget: self, selector: #selector(restoreDisplays), object: nil)
    perform(#selector(restoreDisplays), with: nil, afterDelay: 1.5)
  }
  @objc func restoreDisplays() {
    let key = connectedDisplays()
    guard !key.isEmpty, key != displayKey else { return }
    displayKey = key
    guard AXIsProcessTrusted(), let name = prefs.string(forKey: "auto." + key),
      let data = prefs.data(forKey: "workspaces"),
      let slots = (try? JSONDecoder().decode([String: [Slot]].self, from: data))?[name]
    else { return }
    _ = restoreWorkspace(slots)
  }
  func clearFocus() {
    dimmers.forEach { $0.orderOut(nil) }
    dimmers = []
    focusTimer?.invalidate()
    focusTimer = nil
  }
  func focus(_ window: Window, _ screen: NSScreen, _ frame: CGRect) {
    let bounds = convert(screen.visibleFrame)
    let rect = bounds.insetBy(dx: floor(bounds.width * 0.13), dy: floor(bounds.height * 0.08))
    record([(window, frame)])
    remember(window, frame)
    window.move(rect, within: bounds)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
      guard let actual = window.frame, let active = Window(),
        CFEqual(active.element, window.element)
      else { return }
      let b = screen.visibleFrame
      let r = convert(actual).intersection(b)
      guard !r.isNull else { return }
      for area in [
        CGRect(x: b.minX, y: b.minY, width: b.width, height: r.minY - b.minY),
        CGRect(x: b.minX, y: r.maxY, width: b.width, height: b.maxY - r.maxY),
        CGRect(x: b.minX, y: r.minY, width: r.minX - b.minX, height: r.height),
        CGRect(x: r.maxX, y: r.minY, width: b.maxX - r.maxX, height: r.height),
      ] where !area.isEmpty {
        let shade = NSPanel(
          contentRect: area, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
          defer: false)
        shade.isOpaque = false
        shade.hasShadow = false
        shade.ignoresMouseEvents = true
        shade.level = .floating
        shade.backgroundColor = NSColor.black.withAlphaComponent(0.55)
        shade.orderFrontRegardless()
        self.dimmers.append(shade)
      }
      self.focusTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { _ in
        guard let active = Window(), CFEqual(active.element, window.element), window.frame == actual
        else {
          self.clearFocus()
          return
        }
      }
    }
  }
  func snapAssist(_ tile: Tile, _ w: Window, _ screen: NSScreen) {
    guard prefs.bool(forKey: "assist"), let opposite = tile.opposite else { return }
    let others = windows().filter {
      !CFEqual($0.1.element, w.element) && $0.0.display == screen.number
    }
    guard !others.isEmpty else { return }
    let choices = NSMenu()
    choices.addItem(withTitle: tr("Fill remaining space"), action: nil, keyEquivalent: "")
    for (slot, other) in others.prefix(16) {
      let name =
        NSRunningApplication.runningApplications(withBundleIdentifier: slot.app).first?
        .localizedName ?? slot.app
      let row = choices.addItem(
        withTitle: "\(name) · \(slot.ordinal+1)", action: #selector(fillRemaining(_:)),
        keyEquivalent: "")
      row.target = self
      row.tag = assistChoices.count
      assistChoices.append((other, opposite, screen))
    }
    choices.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    assistChoices = []
  }
  @objc func fillRemaining(_ row: NSMenuItem) {
    let (window, tile, screen) = assistChoices[row.tag]
    if let frame = window.frame {
      apply(tile, screen, window, frame)
      AXUIElementPerformAction(window.element, kAXRaiseAction as CFString)
    }
  }
  func choose(
    _ tile: Tile, _ screen: NSScreen, _ window: Window, _ original: CGRect, shortcut: Bool
  ) {
    assistTask?.cancel()
    let now = ProcessInfo.processInfo.systemUptime
    let cycle = shortcut && prefs.bool(forKey: "cycling")
    if cycle, let last = lastCycle, last.0 == tile, CFEqual(window.element, last.1.element),
      now - last.2 < 1.6
    {
      cycleStep += 1
    } else {
      cycleStep = 0
    }
    lastCycle = cycle ? (tile, window, now) : nil
    let result = tile.cycled(cycleStep)
    apply(result, screen, window, original)
    scheduleAssist(result, window: window, screen: screen, cycling: cycle)
  }

  func scheduleAssist(_ result: Tile, window: Window, screen: NSScreen, cycling cycle: Bool) {
    if prefs.bool(forKey: "assist") && result.opposite != nil {
      assistTask?.cancel()
      let task = DispatchWorkItem { [weak self] in
        guard let active = Window(), CFEqual(active.element, window.element) else { return }
        self?.snapAssist(result, window, screen)
      }
      assistTask = task
      DispatchQueue.main.asyncAfter(deadline: .now() + (cycle ? 1.65 : 0.28), execute: task)
    }
  }
}

extension Controller {
  @objc func welcome() {
    show(0)
    panel?.contentView = NSHostingView(rootView: Welcome())
    panel?.setContentSize(NSSize(width: 540, height: 350))
    panel?.center()
  }
  func restoreHistory(_ index: Int) {
    interruptComposition()
    guard undoStack.indices.contains(index) else { return }
    var changes: [(Window, CGRect)] = []
    for group in undoStack[index...].reversed() {
      for (w, r) in group {
        if let i = changes.firstIndex(where: { CFEqual(w.element, $0.0.element) }) {
          changes[i] = (w, r)
        } else {
          changes.append((w, r))
        }
      }
    }
    let before = changes.compactMap { w, _ in w.frame.map { (w, $0) } }
    undoStack.removeSubrange(index...)
    record(before)
    for (w, r) in changes where w.frame != nil { safeRestore(w, r) }
  }
}
