import Carbon
import Cocoa
import Layout

struct TileKey: Codable, Equatable {
  var key: String
  var modifiers: Int
  static let letters = Array("abcdefghijklmnopqrstuvwxyz0123456789").map(String.init)
  static let labels = letters + ["←", "→", "↑", "↓", "↩", "⌫", "Space"]
  static let codes = [
    0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6,
    29, 18, 19, 20, 21, 23, 22, 26, 28, 25, 123, 124, 126, 125, 36, 51, 49,
  ]
  static let flags: [NSEvent.ModifierFlags] = [
    [.control, .option], [.control, .option, .shift], [.command, .option],
    [.command, .control, .option],
  ]
  static let names = ["⌃⌥", "⌃⌥⇧", "⌥⌘", "⌃⌥⌘"]
  static let masks = [
    controlKey | optionKey, controlKey | optionKey | shiftKey, cmdKey | optionKey,
    cmdKey | controlKey | optionKey,
  ]
  var equivalent: String {
    [
      "←": "\u{f702}", "→": "\u{f703}", "↑": "\u{f700}", "↓": "\u{f701}", "↩": "\r", "⌫": "\u{8}",
      "Space": " ",
    ][key] ?? key
  }
  var title: String { key.isEmpty ? "None" : Self.names[modifiers] + key.uppercased() }
  static let defaults = [
    "←", "→", "↑", "↓", "1", "2", "3", "4", "t", "m", "b", "u", "d", "l", "r", "↩", "⌫", "j", "k",
    "i", "h", "n", "1", "2", "3", "4", "5", "6", "c", "Space", "←", "→", "s", "z", "f", "7", "8",
    "9",
  ].enumerated().map {
    TileKey(key: $0.element, modifiers: ((22...27).contains($0.offset) || $0.offset >= 30) ? 1 : 0)
  }
}

extension Controller {
  func register(_ binding: TileKey, _ i: Int) -> Bool {
    if binding.key.isEmpty { return true }
    guard let index = TileKey.labels.firstIndex(of: binding.key) else { return false }
    var ref: EventHotKeyRef?
    let status = RegisterEventHotKey(
      UInt32(TileKey.codes[index]), UInt32(TileKey.masks[binding.modifiers]),
      EventHotKeyID(signature: 0x4f54_494c, id: UInt32(i)), GetApplicationEventTarget(), 0, &ref)
    guard status == noErr, let ref else { return false }
    keys[i] = ref
    return true
  }
  func assign(_ binding: TileKey, _ i: Int) -> Bool {
    if binding == bindings[i], keys[i] != nil { return true }
    if !binding.key.isEmpty
      && bindings.indices.contains(where: { $0 != i && bindings[$0] == binding })
    {
      return false
    }
    let old = keys[i]
    guard register(binding, i) else { return false }
    if let old { UnregisterEventHotKey(old) }
    if binding.key.isEmpty { keys.removeValue(forKey: i) }
    bindings[i] = binding
    UserDefaults.standard.set(try? JSONEncoder().encode(bindings), forKey: "bindings")
    refreshRow(i)
    return true
  }
  func refreshRow(_ i: Int) {
    let row = rows[i]
    let b = bindings[i]
    row.keyEquivalent = keys[i] == nil ? "" : b.equivalent
    row.keyEquivalentModifierMask = TileKey.flags[b.modifiers]
    row.toolTip = keys[i] == nil && !b.key.isEmpty ? tr("Shortcut unavailable") : nil
  }
  func setupRows() {
    if let data = UserDefaults.standard.data(forKey: "bindings"),
      let saved = try? JSONDecoder().decode([TileKey].self, from: data),
      saved.count <= bindings.count,
      saved.allSatisfy({ TileKey.flags.indices.contains($0.modifiers) })
    {
      bindings.replaceSubrange(0..<saved.count, with: saved)
    }
    let columns = NSMenu(title: tr("Columns"))
    let sixths = NSMenu(title: tr("Sixths"))
    for (i, tile) in Tile.allCases.enumerated() {
      if [4, 8, 11, 15].contains(i) { menu.addItem(.separator()) }
      let parent = (17...21).contains(i) ? columns : ((22...27).contains(i) ? sixths : menu)
      let row = parent.addItem(
        withTitle: tr(tile.rawValue), action: #selector(selectTile), keyEquivalent: "")
      row.target = self
      row.image = tile.menuIcon
      row.tag = i
      rows.append(row)
    }
    for sub in [sixths, columns] {
      let row = NSMenuItem(title: sub.title, action: nil, keyEquivalent: "")
      row.submenu = sub
      row.image = NSImage(
        systemSymbolName: sub === columns ? "rectangle.split.3x1" : "rectangle.split.3x2",
        accessibilityDescription: nil)
      menu.insertItem(row, at: 20)
    }
    let picker = NSMenuItem(
      title: tr("Layout picker…"), action: #selector(showPicker), keyEquivalent: "")
    picker.image = NSImage(systemSymbolName: "square.grid.2x2", accessibilityDescription: nil)
    picker.target = self
    menu.insertItem(picker, at: 1)
    menu.insertItem(.separator(), at: 2)
    rows.append(picker)
    let actions = NSMenu(title: tr("Window actions"))
    for action in Action.allCases {
      let row = actions.addItem(
        withTitle: tr(action.title), action: #selector(selectTile), keyEquivalent: "")
      row.target = self
      row.tag = rows.count
      rows.append(row)
    }
    let tools = NSMenuItem(title: actions.title, action: nil, keyEquivalent: "")
    tools.submenu = actions
    tools.image = NSImage(systemSymbolName: "arrow.left.arrow.right", accessibilityDescription: nil)
    menu.insertItem(tools, at: 2)
    for i in rows.indices {
      _ = register(bindings[i], i)
      refreshRow(i)
    }
    menu.addItem(.separator())
    menu.addItem(withTitle: tr("Workspaces…"), action: #selector(showSpaces), keyEquivalent: "")
      .target = self
    menu.addItem(withTitle: tr("Settings…"), action: #selector(showSettings), keyEquivalent: ",")
      .target =
      self
  }
}
