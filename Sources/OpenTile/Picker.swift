import Layout
import SwiftUI

extension Controller {
  @objc func showPicker() { show(0) }
  @objc func showTools() { show(5) }
  @objc func showSpaces() { show(1) }
  @objc func showSettings() { show(3) }
  @objc func showKeys() { show(2) }
  @objc func showDragRegions() { editDragRegions(fromSettings: false) }
  func editDragRegions(fromSettings: Bool, shift: Bool = false) {
    presentPanel(size: DragRegionEditor.size) {
      DragRegionEditor(showingShift: shift, fromSettings: fromSettings)
    }
  }
  func show(_ tab: Int) {
    presentPanel(size: NSSize(width: 630, height: 564)) { PickerView(tab: tab) }
  }
  private func presentPanel<Content: View>(size: NSSize, content: () -> Content) {
    hideHover()
    clearFocus()
    if column.isShown {
      column.close()
    } else if panel?.isVisible != true {
      captured = AXIsProcessTrusted() ? Window() : nil
    }
    let p =
      panel
      ?? NSPanel(
        contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
        backing: .buffered, defer: false)
    p.delegate = self
    p.title = "OpenTile"
    p.titleVisibility = .hidden
    p.titlebarAppearsTransparent = true
    p.isReleasedWhenClosed = false
    p.level = .floating
    p.hidesOnDeactivate = true
    p.contentView = NSHostingView(rootView: content())
    p.setContentSize(size)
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
      RoundedRectangle(cornerRadius: 7).fill(Color.secondary.opacity(0.11))
        .overlay(
          RoundedRectangle(cornerRadius: 7).stroke(Color.secondary.opacity(0.34), lineWidth: 1))
      if let r {
        RoundedRectangle(cornerRadius: 3).fill(
          LinearGradient(
            colors: [
              Color(red: 0.12, green: 0.74, blue: 0.96), Color(red: 0.12, green: 0.37, blue: 0.97),
            ], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .frame(width: r.width, height: r.height).position(x: r.midX + 3, y: 39 - r.midY)
      } else {
        Image(systemName: "arrow.uturn.backward").foregroundStyle(Color.accentColor)
      }
    }.frame(width: 60, height: 42)
  }
}

struct Card: View {
  let index: Int
  var showKey = false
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
        if showKey {
          Text(controller.keys[index] != nil ? controller.bindings[index].title : " ").font(
            .system(size: 11, weight: .medium)
          ).foregroundStyle(.secondary)
        }
      }.frame(maxWidth: .infinity).frame(height: showKey ? 103 : 84)
        .background(
          hover ? Color.accentColor.opacity(0.13) : Color.primary.opacity(0.045),
          in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 12).stroke(
            hover ? Color.accentColor : Color.primary.opacity(0.075)))
    }.accessibilityLabel(Text(tr(tile.rawValue))).buttonStyle(.plain).onHover {
      hover = $0
      controller.hover(tile, active: $0)
    }.onDisappear { controller.hover(tile, active: false) }.help(controller.bindings[index].title)
  }
}

struct PickerView: View {
  @State var tab: Int
  @State private var group = 0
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
    VStack(spacing: 11) {
      HStack(spacing: 8) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 32, height: 32)
        Text("OpenTile").font(.system(size: 19, weight: .bold, design: .rounded))
        Spacer()
        Button {
          controller.menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        } label: {
          Image(systemName: "ellipsis.circle").font(.system(size: 18)).frame(width: 28, height: 28)
        }
        .buttonStyle(.plain).help("Window actions").accessibilityLabel(Text("Window actions"))
      }
      Picker("OpenTile", selection: $tab) {
        Text("Layouts").tag(0)
        Text("Workspaces").tag(1)
        Text("Shortcuts").tag(2)
        Text("Settings").tag(3)
        Text("Studio").tag(4)
        Text("Tools").tag(5)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 582).onChange(of: tab) { _ in
        message = ""
      }
      Divider()
      if tab == 0 {
        HStack(spacing: 6) {
          ForEach(0..<4, id: \.self) { i in
            let active = group == i
            Button {
              group = i
            } label: {
              Text(tr(["Halves & corners", "Rows", "Columns", "Sixths"][i])).font(
                .system(size: 12, weight: .semibold)
              )
              .foregroundStyle(active ? Color.accentColor : Color.secondary)
              .padding(.horizontal, 11).padding(.vertical, 6)
              .background(active ? Color.accentColor.opacity(0.14) : .clear, in: Capsule())
            }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
          }
          Spacer()
        }
        let presets = [Array(0...7), Array(8...14), Array(17...21), Array(22...27)][group]
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible()), count: group >= 2 ? 3 : 4), spacing: 9
        ) {
          ForEach(presets, id: \.self) { Card(index: $0, showKey: true) }
        }
        if controller.captured == nil {
          Text("Focus a window and reopen the picker to arrange it.").font(.caption)
            .foregroundStyle(.secondary)
        }
        HStack {
          ForEach([28, 15, 16], id: \.self) { i in
            Button {
              controller.performTile(i)
            } label: {
              Label(
                tr(Tile.allCases[i].rawValue),
                systemImage: i == 28
                  ? "scope"
                  : (i == 15 ? "arrow.up.left.and.arrow.down.right" : "arrow.uturn.backward")
              ).frame(maxWidth: .infinity)
            }.controlSize(.large).help(controller.bindings[i].title)
          }
        }
        HStack(spacing: 8) {
          ForEach(0..<3, id: \.self) { i in ZoneButton(index: i) }
        }
      } else if tab == 1 {
        spaces
      } else if tab == 2 {
        shortcuts
      } else {
        if tab == 5 {
          ToolsView()
        } else if tab == 4 {
          Studio()
        } else {
          Preferences(
            editDragRegions: { controller.editDragRegions(fromSettings: true) },
            editShiftLayout: { controller.editDragRegions(fromSettings: true, shift: true) })
        }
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
    }.padding(.horizontal, 24).padding(.bottom, 18).padding(.top, 8).frame(width: 630, height: 564)
      .background(Color(nsColor: .windowBackgroundColor))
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
          !Command.validName(name.trimmingCharacters(in: .whitespacesAndNewlines))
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
              message = tr("Placed exactly") + " \(count) / \(slots.count)"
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
  func windowWillClose(_ notification: Notification) {
    hideHover()
    cancelArrangement()
  }
  func windowDidResignKey(_ notification: Notification) { hideHover() }
}

struct ZoneButton: View {
  let index: Int
  @State private var hovered = false
  var body: some View {
    let i = Tile.allCases.count + 1 + Action.zone1.rawValue + index
    let r = savedZones()[index].frame(in: CGRect(x: 2, y: 2, width: 42, height: 28))
    Button {
      controller.performTile(i)
    } label: {
      HStack(spacing: 10) {
        ZStack {
          RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.12))
          RoundedRectangle(cornerRadius: 2).fill(
            LinearGradient(
              colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
          ).frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
        }.frame(width: 46, height: 32)
        VStack(alignment: .leading, spacing: 3) {
          Text(controller.rows[i].title).font(.system(size: 12, weight: .medium))
          if controller.keys[i] != nil {
            Text(controller.bindings[i].title).font(.caption).foregroundStyle(.secondary)
          }
        }
      }.frame(maxWidth: .infinity).frame(height: 61)
        .background(
          Color.teal.opacity(hovered ? 0.2 : 0.08), in: RoundedRectangle(cornerRadius: 10)
        )
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.teal.opacity(hovered ? 0.8 : 0.2)))
    }.buttonStyle(.plain).onHover { hovered = $0 }
  }
}
