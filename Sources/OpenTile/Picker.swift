import Layout
import SwiftUI

extension Controller {
  @objc func showPicker() { show(0) }
  @objc func showSpaces() { show(1) }
  @objc func showSettings() { show(3) }
  @objc func showKeys() { show(2) }
  func show(_ tab: Int) {
    hideHover()
    clearFocus()
    if panel?.isVisible != true { captured = AXIsProcessTrusted() ? Window() : nil }
    let p =
      panel
      ?? NSPanel(
        contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
        backing: .buffered, defer: false)
    p.delegate = self
    p.title = "OpenTile"
    p.titlebarAppearsTransparent = true
    p.isReleasedWhenClosed = false
    p.level = .floating
    p.hidesOnDeactivate = true
    p.contentView = NSHostingView(rootView: PickerView(tab: tab))
    p.setContentSize(NSSize(width: 630, height: 544))
    p.center()
    panel = p
    NSApp.activate(ignoringOtherApps: true)
    p.makeKeyAndOrderFront(nil)
  }
}

struct Diagram: View {
  let tile: Tile
  var body: some View {
    let r = tile.frame(in: CGRect(x: 0, y: 0, width: 54, height: 36))
    ZStack {
      RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.12))
      if let r {
        RoundedRectangle(cornerRadius: 3).fill(Color.accentColor.gradient)
          .frame(width: r.width, height: r.height).position(x: r.midX + 3, y: 39 - r.midY)
      } else {
        Image(systemName: "arrow.uturn.backward").foregroundStyle(Color.accentColor)
      }
    }.frame(width: 60, height: 42)
  }
}

struct Card: View {
  let index: Int
  @State private var hover = false
  var body: some View {
    let tile = Tile.allCases[index]
    Button {
      controller.performTile(index)
    } label: {
      VStack(spacing: 6) {
        Diagram(tile: tile)
        Text(tr(tile.rawValue)).font(.system(size: 12, weight: .medium)).lineLimit(1)
          .minimumScaleFactor(0.8)
      }.frame(maxWidth: .infinity).frame(height: 84)
        .background(
          hover ? Color.accentColor.opacity(0.13) : Color.primary.opacity(0.045),
          in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(hover ? Color.accentColor : .clear))
    }.accessibilityLabel(Text(tr(tile.rawValue))).buttonStyle(.plain).onHover {
      hover = $0
      controller.hover(tile, active: $0)
    }.onDisappear { controller.hover(tile, active: false) }.help(controller.bindings[index].title)
  }
}

struct PickerView: View {
  @State var tab: Int
  @State private var name = ""
  @State private var message = ""
  @AppStorage("linked") var linked = false
  @AppStorage("workspaces") var data = Data()
  @State private var selection = 0
  @State private var choice = controller.bindings[0]
  @State private var deleting = ""
  var saved: [String: [Slot]] {
    (try? JSONDecoder().decode([String: [Slot]].self, from: data)) ?? [:]
  }
  func store(_ records: [String: [Slot]]) {
    if let encoded = try? JSONEncoder().encode(records) { data = encoded }
  }
  var body: some View {
    VStack(spacing: 14) {
      Picker("OpenTile", selection: $tab) {
        Text("Layouts").tag(0)
        Text("Workspaces").tag(1)
        Text("Shortcuts").tag(2)
        Text("Settings").tag(3)
        Text("Studio").tag(4)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 554).onChange(of: tab) { _ in
        message = ""
      }
      Divider()
      if tab == 0 {
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            if controller.captured == nil {
              Text("Focus a window and reopen the picker to arrange it.").foregroundStyle(
                .secondary)
            }
            section("Halves & corners", Array(0...7), 4)
            section("Rows", Array(8...14), 4)
            section("Columns", Array(17...21), 5)
            section("Sixths", Array(22...27), 3)
            section("Window", [28, 15, 16], 3)
          }.padding(.horizontal, 3).padding(.bottom)
        }
      } else if tab == 1 {
        spaces
      } else if tab == 2 {
        shortcuts
      } else {
        if tab == 4 { Studio() } else { Preferences() }
      }
      Spacer(minLength: 0)
      if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
      Divider()
      HStack {
        Toggle("Link adjacent tiled windows on resize", isOn: $linked).toggleStyle(.switch)
          .controlSize(.small)
          .onChange(of: linked) { _ in controller.configureDrag() }
        Spacer()
        Button("Done") { controller.panel?.close() }.keyboardShortcut(.cancelAction)
      }
    }.padding(.horizontal, 24).padding(.bottom, 18).padding(.top, 36).frame(width: 630, height: 544)
      .background(Color(nsColor: .windowBackgroundColor))
  }
  func section(_ label: String, _ indexes: [Int], _ count: Int) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(tr(label)).font(.headline)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: count), spacing: 8) {
        ForEach(indexes, id: \.self) { Card(index: $0) }
      }
    }
  }
  var spaces: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Save this arrangement").font(.title2.bold())
      Text(
        "Restores open windows by app and window order. Hidden and minimized windows are skipped."
      ).foregroundStyle(.secondary)
      HStack {
        TextField("Workspace name", text: $name).textFieldStyle(.roundedBorder)
        Button("Save") {
          let slots = controller.windows().map { $0.0 }
          guard !slots.isEmpty else {
            message = tr("No eligible windows found.")
            return
          }
          var all = saved
          all[name.trimmingCharacters(in: .whitespacesAndNewlines)] = slots
          store(all)
          name = ""
          message = tr("Saved locally.")
        }.disabled(
          name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || saved[name.trimmingCharacters(in: .whitespacesAndNewlines)] != nil)
      }
      ScrollView {
        ForEach(saved.keys.sorted(), id: \.self) { key in
          HStack {
            Image(systemName: "macwindow.on.rectangle").foregroundStyle(Color.accentColor)
            Text(key).bold()
            Text("\(saved[key]?.count ?? 0) " + tr("Windows")).foregroundStyle(.secondary)
            Spacer()
            Button("Restore") {
              let slots = saved[key] ?? []
              let count = controller.restoreWorkspace(slots)
              message = tr("Matched") + " \(count) / \(slots.count)"
            }
            Button {
              deleting = key
            } label: {
              Image(systemName: "trash")
            }.accessibilityLabel(Text("Delete workspace")).help("Delete workspace")
          }.padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
        }
      }
    }.alert(
      "Delete this workspace?",
      isPresented: Binding(get: { !deleting.isEmpty }, set: { if !$0 { deleting = "" } })
    ) {
      Button("Delete", role: .destructive) {
        var all = saved
        for key in prefs.dictionaryRepresentation().keys
        where key.hasPrefix("auto.") && prefs.string(forKey: key) == deleting {
          prefs.removeObject(forKey: key)
        }
        all.removeValue(forKey: deleting)
        store(all)
      }
      Button("Cancel", role: .cancel) {}
    }
  }
  var shortcuts: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Global shortcuts").font(.title2.bold())
      Picker("Action", selection: $selection) {
        ForEach(controller.rows.indices, id: \.self) { i in Text(controller.rows[i].title).tag(i) }
      }.onChange(of: selection) { i in
        choice = controller.bindings[i]
        message = ""
      }
      HStack {
        Picker("Modifiers", selection: $choice.modifiers) {
          ForEach(TileKey.names.indices, id: \.self) { i in Text(TileKey.names[i]).tag(i) }
        }
        Picker("Key", selection: $choice.key) {
          Text("None").tag("")
          ForEach(TileKey.labels, id: \.self) { key in Text(key.uppercased()).tag(key) }
        }
      }
      HStack {
        Button("Use default") { choice = TileKey.defaults[selection] }
        Spacer()
        Button("Apply") {
          message =
            controller.assign(choice, selection)
            ? tr("Saved") + " \(choice.title)" : tr("Shortcut in use. Choose another combination.")
        }.buttonStyle(.borderedProminent)
      }
      Text("Choose None to turn off a shortcut. Letter keys use US keyboard positions.")
        .foregroundStyle(.secondary)
    }
  }
}

extension Controller: NSWindowDelegate {
  func windowWillClose(_ notification: Notification) { hideHover() }
  func windowDidResignKey(_ notification: Notification) { hideHover() }
}
