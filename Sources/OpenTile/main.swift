import Carbon
import Cocoa
import Layout

struct Window {
  let element: AXUIElement
  init(element: AXUIElement) { self.element = element }
  init?() {
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
    var value: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(
        AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute as CFString, &value)
        == .success,
      let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    element = value as! AXUIElement
  }
  func read<T>(_ key: String, _ type: AXValueType, _ output: inout T) -> Bool {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success,
      let value, CFGetTypeID(value) == AXValueGetTypeID()
    else { return false }
    return withUnsafeMutablePointer(to: &output) { AXValueGetValue(value as! AXValue, type, $0) }
  }
  var frame: CGRect? {
    var r = CGRect.zero
    guard read(kAXPositionAttribute, .cgPoint, &r.origin), read(kAXSizeAttribute, .cgSize, &r.size)
    else { return nil }
    return r
  }
  func move(_ rect: CGRect, within bounds: CGRect? = nil) {
    guard !rect.isEmpty else { return }
    var r = rect
    let sizeValue = AXValueCreate(.cgSize, &r.size)!
    AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
    if let bounds, let actual = frame {
      r.origin = fittedOrigin(rect, actual: actual.size, bounds: bounds)
    }
    let pos = AXValueCreate(.cgPoint, &r.origin)!
    let result = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, pos)
    AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
    guard result == .success else {
      NSSound.beep()
      return
    }
    guard let bounds else { return }
    // Some apps apply their size constraint after the AX setter returns.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
      guard NSEvent.pressedMouseButtons == 0, let actual = self.frame,
        abs(actual.minX - r.minX) < 2, abs(actual.minY - r.minY) < 2
      else { return }
      var point = fittedOrigin(rect, actual: actual.size, bounds: bounds)
      if point != actual.origin, let value = AXValueCreate(.cgPoint, &point) {
        AXUIElementSetAttributeValue(self.element, kAXPositionAttribute as CFString, value)
      }
    }
  }
}

func convert(_ r: CGRect) -> CGRect {
  flip(r, primaryHeight: NSScreen.screens.first?.frame.height ?? 0)
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
  lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  let menu = NSMenu()
  let column = NSPopover()
  let permission = NSMenuItem(
    title: tr("Allow Accessibility…"), action: #selector(authorize), keyEquivalent: "")
  let toggle = NSMenuItem(
    title: tr("Snap when dragging"), action: #selector(changeDrag), keyEquivalent: "")
  var history: [(Window, CGRect)] = []
  var keys: [Int: EventHotKeyRef] = [:]
  var rows: [NSMenuItem] = []
  var bindings = TileKey.defaults
  var panel: NSPanel?
  var captured: Window?
  var hovering: Tile?
  var undoStack: [[(Window, CGRect)]] = []
  var commandTargets: [Placement]?
  var arrangementID = UUID()
  var arrangingApps = Set<String>()
  var palettePanel: NSPanel?
  var paletteTiles: [Tile] = []
  var paletteRects: [CGRect] = []
  var pointerTap: CFMachPort?
  var pointerEdit: PointerEdit?
  var timer: Timer?
  var focusTimer: Timer?
  var dimmers: [NSPanel] = []
  var displayKey = ""
  var assistTask: DispatchWorkItem?
  var assistChoices: [(Window, Tile, NSScreen)] = []
  var lastCycle: (Tile, Window, TimeInterval)?
  var cycleStep = 0
  var mouseMonitor: Any?
  var drag: (Window, CGRect, CGPoint)?
  var pending: (Tile, NSScreen)?
  let preview = NSPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)

  func applicationDidFinishLaunching(_ notification: Notification) {
    if CommandLine.arguments.dropFirst().first == "--command" {
      cli(Array(CommandLine.arguments.dropFirst(2)))
      return
    }
    let logo = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
      NSColor.black.setFill()
      for r in [
        CGRect(x: 1, y: 2, width: 8, height: 14), CGRect(x: 11, y: 10, width: 8, height: 6),
        CGRect(x: 11, y: 2, width: 8, height: 6),
      ] {
        NSBezierPath(roundedRect: r, xRadius: 1.6, yRadius: 1.6).fill()
      }
      return true
    }
    logo.isTemplate = true
    logo.accessibilityDescription = "OpenTile"
    item.button?.image = logo
    setupStatusButton()
    menu.delegate = self
    menu.minimumWidth = 262
    permission.target = self
    menu.addItem(permission)
    preview.backgroundColor = .controlAccentColor.withAlphaComponent(0.28)
    preview.isOpaque = false
    preview.ignoresMouseEvents = true
    preview.level = .floating
    preview.collectionBehavior = [.canJoinAllSpaces, .transient]
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, _ in
        var id = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
          id.signature == 0x4f54_494c
        else { return OSStatus(eventNotHandledErr) }
        controller.performTile(Int(id.id), shortcut: true)
        return noErr
      }, 1, &spec, nil, nil)
    setupRows()
    if CommandLine.arguments.contains("--column") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        if let button = self.item.button { self.openFromMenuBar(button) }
      }
    }
    setupAutomation()
    NotificationCenter.default.addObserver(
      self, selector: #selector(configurePointer),
      name: Notification.Name("OpenTilePointerChanged"), object: nil)
    #if canImport(Sparkle)
      _ = updater
    #endif
    if CommandLine.arguments.contains("--picker") {
      DispatchQueue.main.async { self.showPicker() }
    }
    #if DEBUG
      if let path = ProcessInfo.processInfo.environment["OPENTILE_RENDER"] {
        DispatchQueue.main.async {
          let tab = Int(ProcessInfo.processInfo.environment["OPENTILE_TAB"] ?? "0") ?? 0
          if tab == 5 { self.welcome() } else { self.show(tab) }
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            let v = self.panel!.contentView!
            let bitmap = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
            v.cacheDisplay(in: v.bounds, to: bitmap)
            try! bitmap.representation(using: .png, properties: [:])!.write(
              to: URL(fileURLWithPath: path))
            NSApp.terminate(nil)
          }
        }
      }
    #endif
    menu.addItem(.separator())
    toggle.target = self
    menu.addItem(toggle)
    configureDrag()
    menu.addItem(
      withTitle: tr("Quit OpenTile"), action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q"
    )
    menu.insertItem(
      withTitle: tr("Getting started…"), action: #selector(welcome), keyEquivalent: "",
      at: menu.items.count - 1
    ).target = self
    updateAccess()
    #if !DEBUG
      if !AXIsProcessTrusted() && !prefs.bool(forKey: "welcomed")
        && !CommandLine.arguments.contains("--picker")
      {
        DispatchQueue.main.async { self.welcome() }
      }
    #endif
    Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
      self?.updateAccess()
    }
  }
  func menuNeedsUpdate(_ menu: NSMenu) { updateAccess() }
  private var trusted: Bool?
  private func updateAccess() {
    let allowed = AXIsProcessTrusted()
    guard trusted != allowed else { return }
    trusted = allowed
    configurePointer()
    UserDefaults.standard.set(allowed, forKey: "lastAccessCheck")
    permission.isHidden = allowed
    permission.image = NSImage(systemSymbolName: "lock.open", accessibilityDescription: nil)
    permission.title = allowed ? tr("Window control enabled") : tr("Enable window control…")
    permission.action = allowed ? nil : #selector(authorize)
    item.button?.toolTip = allowed ? tr("OpenTile · Right-click for menu") : permission.title
    if !allowed {
      assistTask?.cancel()
      cancelArrangement()
      hidePalette()
      clearFocus()
      drag = nil
      pending = nil
      preview.orderOut(nil)
    }
  }
  @objc func authorize() {
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
    _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
  }
  @objc func selectTile(_ sender: NSMenuItem) { performTile(sender.tag) }
  func performTile(_ index: Int, shortcut: Bool = false) {
    guard bindings.indices.contains(index) else { return }
    interruptComposition()
    let fromColumn = column.isShown
    if fromColumn { column.close() }
    assistTask?.cancel()
    if !dimmers.isEmpty {
      clearFocus()
      if index == Tile.allCases.count + 1 + Action.focusMode.rawValue {
        undoArrangement()
        return
      }
    }
    guard AXIsProcessTrusted() else {
      updateAccess()
      welcome()
      NSSound.beep()
      return
    }
    if index == Tile.allCases.count {
      showPicker()
      return
    }
    hideHover()
    if index == Tile.allCases.count + 1 + Action.undo.rawValue {
      undoArrangement()
      return
    }
    guard let window = (fromColumn || panel?.isVisible == true) ? captured : Window(),
      let frame = window.frame
    else {
      NSSound.beep()
      return
    }
    guard let screen = screenFor(frame) else { return }
    panel?.close()
    if let action = Action(rawValue: index - Tile.allCases.count - 1) {
      run(action, window: window, frame: frame, screen: screen)
      return
    }
    choose(Tile.allCases[index], screen, window, frame, shortcut: shortcut)
  }
  func screenFor(_ frame: CGRect) -> NSScreen? {
    func area(_ screen: NSScreen) -> CGFloat {
      let overlap = convert(screen.frame).intersection(frame)
      return overlap.width * overlap.height
    }
    return NSScreen.screens.max(by: { area($0) < area($1) })
  }
  func apply(_ tile: Tile, _ screen: NSScreen, _ window: Window, _ original: CGRect) {
    let index = history.firstIndex { CFEqual($0.0.element, window.element) }
    if let rect = target(tile, screen, original) {
      record([(window, original)])
      remember(window, original)
      window.move(rect, within: convert(screen.visibleFrame))
      if window.frame != original { snapFeedback() }
    } else if let index {
      record([(window, original)])
      safeRestore(window, history.remove(at: index).1)
    } else {
      NSSound.beep()
    }
  }
  @objc func changeDrag() {
    UserDefaults.standard.set(toggle.state == .on, forKey: "disableDrag")
    configureDrag()
  }
  func configureDrag() {
    hidePalette()
    timer?.invalidate()
    if let monitor = mouseMonitor {
      NSEvent.removeMonitor(monitor)
      mouseMonitor = nil
    }
    drag = nil
    pending = nil
    preview.orderOut(nil)
    toggle.state = UserDefaults.standard.bool(forKey: "disableDrag") ? .off : .on
    if toggle.state == .on || UserDefaults.standard.bool(forKey: "linked") {
      mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
        .leftMouseDown, .leftMouseDragged, .leftMouseUp,
      ]) { [weak self] event in
        guard let self else { return }
        if event.type == .leftMouseDown {
          self.timer?.invalidate()
          self.hidePalette()
          self.drag = nil
          self.pending = nil
          self.poll()
        } else if event.type == .leftMouseUp {
          self.timer?.invalidate()
          if let (w, original, mouse) = self.drag {
            self.updateDrag(w, original, mouse, NSEvent.mouseLocation)
          }
          self.finishDrag()
        } else if self.timer?.isValid != true {
          self.timer = Timer.scheduledTimer(withTimeInterval: 1 / 30, repeats: false) {
            [weak self] _ in self?.poll()
          }
        }
      }
    }
  }
  func finishDrag() {
    if let (window, original, _) = drag, window.frame != original { interruptComposition() }
    hidePalette()
    if let (window, frame, _) = drag, let (tile, screen) = pending {
      choose(tile, screen, window, frame, shortcut: false)
    } else if let (w, start, _) = drag {
      resizeNeighbors(w, start)
    }
    if pending != nil { preview.orderOut(nil) }
    drag = nil
    pending = nil
  }
  func poll() {
    guard NSEvent.pressedMouseButtons & 1 != 0 else { return }
    let point = NSEvent.mouseLocation
    guard let (window, start, mouse) = drag else {
      if trusted == true, let w = Window(), let frame = w.frame,
        convert(frame).insetBy(dx: -6, dy: -6).contains(point)
      {
        drag = (w, frame, point)
      }
      return
    }
    updateDrag(window, start, mouse, point)
  }
  func dragChoice(_ point: CGPoint, _ screen: NSScreen) -> Tile? {
    if prefs.bool(forKey: "snapPalette") && NSEvent.modifierFlags.contains(.shift) {
      return paletteChoice(point, screen: screen)
    }
    hidePalette()
    return Tile.edge(point, in: screen.frame)
  }
  func updateDrag(_ window: Window, _ start: CGRect, _ mouse: CGPoint, _ point: CGPoint) {
    if !arrangingApps.isEmpty, window.frame != start { interruptComposition() }
    let previous = pending
    pending = nil
    defer { if pending == nil && previous != nil { preview.orderOut(nil) } }
    guard toggle.state == .on,
      let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }),
      let current = window.frame,
      current.size == start.size, hypot(current.minX - start.minX, current.minY - start.minY) > 5,
      abs(current.minX - start.minX - point.x + mouse.x) < 20,
      let tile = dragChoice(point, screen),
      let rect = tile.frame(in: screen.visibleFrame)
    else { return }
    pending = (tile, screen)
    if previous?.0 != tile || previous?.1 != screen {
      previewStyle()
      preview.setFrame(spaced(rect, in: screen.visibleFrame, gap: gap), display: true)
      preview.orderFrontRegardless()
    }
  }
}

let controller = Controller()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.delegate = controller
app.run()
