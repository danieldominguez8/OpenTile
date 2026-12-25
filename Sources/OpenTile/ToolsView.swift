import Layout
import SwiftUI
import UniformTypeIdentifiers

struct WindowChoice: Identifiable {
  let id = UUID()
  let slot: Slot
  let window: Window
  var label: String { appName(slot.app) + " · " + String(slot.ordinal + 1) }
}

func appName(_ id: String) -> String {
  guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return id }
  return FileManager.default.displayName(atPath: url.path)
}

struct ToolsView: View {
  @State private var mode = 0
  @State private var choices: [WindowChoice] = []
  @State private var selected = Set<UUID>()
  @State private var screenID: UInt32 = 0
  @State private var style = SplitStyle.columns
  @State private var message = ""
  @State private var layouts = compositions()
  @State private var draft = Composition(name: "", style: .main, apps: [])
  @State private var originalName: String?
  @State private var openMissing = false
  @State private var busy = false
  @State private var displays = NSScreen.screens
  @AppStorage("menuOrder") private var menuData = ""
  private var order: TileMenuOrder { TileMenuOrder(raw: menuData) }
  private var display: NSScreen? { displays.first { $0.number == screenID } }
  private var picked: [Window] { choices.filter { selected.contains($0.id) }.map(\.window) }

  var body: some View {
    VStack(spacing: 8) {
      Picker("Tools", selection: $mode) {
        Text("Arrange").tag(0)
        Text("Composer").tag(1)
        Text("Menu").tag(2)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 380)
      if mode != 2 {
        HStack {
          Picker("Destination", selection: $screenID) {
            ForEach(displays, id: \.number) { s in Text(s.localizedName).tag(s.number) }
          }
          Button("Refresh") { reload() }
        }.disabled(busy)
      }
      if mode == 0 { arrangement } else if mode == 1 { composer } else { menuEditor }
      if !message.isEmpty {
        Text(message).font(.callout).foregroundStyle(.secondary).fixedSize(
          horizontal: false, vertical: true)
      }
    }.onAppear { reload() }.onChange(of: mode) { _ in
      if busy { controller.interruptComposition() }
      reload()
    }
    .onReceive(
      NotificationCenter.default.publisher(
        for: NSApplication.didChangeScreenParametersNotification)
    ) { _ in reload() }
  }
  func reload() {
    displays = NSScreen.screens
    if display == nil {
      screenID = controller.pointerDisplay?.number ?? displays.first?.number ?? 0
    }
    choices =
      AXIsProcessTrusted()
      ? controller.windows().map { WindowChoice(slot: $0.0, window: $0.1) } : []
    selected = []
    message = ""
  }
  func place(_ plans: [Placement]) {
    controller.interruptComposition()
    let count = controller.place(plans)
    reload()
    message = controller.placementMessage(count, plans.count)
  }
  var arrangement: some View {
    VStack(spacing: 10) {
      HStack {
        Button("Fill free space") {
          if let w = controller.captured { place(controller.vacant(w).map { [$0] } ?? []) }
        }.disabled(controller.captured == nil)
        Button("Rescue windows") { if let display { place(controller.rescueTargets(display)) } }
        Spacer()
        Button("Undo") {
          controller.undoArrangement()
          reload()
        }
      }
      HStack {
        Text("Select windows").font(.headline)
        Spacer()
        Button("On display") {
          selected = Set(choices.filter { $0.slot.display == screenID }.map(\.id))
        }
        Button("All") { selected = Set(choices.map(\.id)) }
        Button("None") { selected = [] }
      }
      ScrollView {
        LazyVStack(spacing: 4) {
          ForEach(choices) { item in
            HStack {
              Toggle(
                item.label,
                isOn: Binding(
                  get: { selected.contains(item.id) },
                  set: { if $0 { selected.insert(item.id) } else { selected.remove(item.id) } })
              ).toggleStyle(.checkbox)
              Spacer()
              Text(displays.first { $0.number == item.slot.display }?.localizedName ?? "").font(
                .caption
              ).foregroundStyle(.secondary)
            }.padding(8).background(
              Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
          }
        }
        if choices.isEmpty { Text("No eligible windows found.") }
      }
      HStack {
        stylePicker($style)
        Button("Split") {
          if let display {
            place(controller.split(picked, on: display, style: style, zones: savedZones()))
          }
        }
        .buttonStyle(.borderedProminent).disabled(
          picked.count < 2 || (style == .custom && picked.count > 3))
        Button("Send to display") { if let display { place(controller.send(picked, to: display)) } }
          .disabled(picked.isEmpty || displays.count < 2)
        Button("Rotate") {
          if let display { place(controller.send(picked, to: display, rotate: true)) }
        }.disabled(picked.isEmpty || displays.count < 2)
      }
    }
  }
  func stylePicker(_ value: Binding<SplitStyle>) -> some View {
    Picker("Layout", selection: value) {
      ForEach(SplitStyle.allCases, id: \.self) { style in Text(tr(style.rawValue)).tag(style) }
    }
  }
  func saveMenu(_ edit: (inout TileMenuOrder) -> Void) {
    var copy = order
    edit(&copy)
    menuData = copy.raw
  }
  var menuEditor: some View {
    VStack {
      HStack {
        Text("Pin layouts to the top. Hide them only in the compact menu.").font(.callout)
        Spacer()
        Button("Reset") { menuData = "" }
      }
      ScrollView {
        LazyVStack(spacing: 3) {
          ForEach(
            order.favorites + Tile.allCases.filter { !order.favorites.contains($0) }, id: \.self
          ) { tile in
            let pinned = order.favorites.contains(tile)
            let hidden = order.hidden.contains(tile)
            HStack {
              Image(nsImage: tile.menuIcon ?? NSImage()).accessibilityHidden(true)
              Text(tr(tile.rawValue))
              Spacer()
              if pinned {
                Button {
                  saveMenu { $0.shift(tile, by: -1) }
                } label: {
                  Image(systemName: "arrow.up")
                }.accessibilityLabel(Text("Move up")).disabled(order.favorites.first == tile)
                Button {
                  saveMenu { $0.shift(tile, by: 1) }
                } label: {
                  Image(systemName: "arrow.down")
                }.accessibilityLabel(Text("Move down")).disabled(order.favorites.last == tile)
              }
              Button {
                saveMenu { $0.pin(tile) }
              } label: {
                Image(systemName: pinned ? "star.fill" : "star").foregroundStyle(
                  pinned ? Color.orange : Color.secondary)
              }
              .accessibilityLabel(Text(tr(pinned ? "Unpin" : "Pin") + " " + tr(tile.rawValue)))
              Button {
                saveMenu { $0.hide(tile) }
              } label: {
                Image(systemName: hidden ? "eye.slash" : "eye")
              }
              .accessibilityLabel(Text(tr(hidden ? "Show" : "Hide") + " " + tr(tile.rawValue)))
            }.padding(7).background(
              Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
          }
        }
      }
    }
  }

  func addApplication() {
    let chooser = NSOpenPanel()
    chooser.allowedContentTypes = [.applicationBundle]
    chooser.directoryURL = URL(fileURLWithPath: "/Applications")
    chooser.allowsMultipleSelection = false
    guard chooser.runModal() == .OK, let url = chooser.url,
      let id = Bundle(url: url)?.bundleIdentifier
    else { return }
    add(id)
  }
  func add(_ id: String) {
    guard id != Bundle.main.bundleIdentifier, !draft.apps.contains(id), draft.apps.count < 6 else {
      return
    }
    draft.apps.append(id)
  }
  func persist() {
    if let data = try? JSONEncoder().encode(layouts) { prefs.set(data, forKey: "compositions") }
  }
  func clear() {
    draft = Composition(name: "", style: .main, apps: [])
    originalName = nil
    openMissing = false
  }
  var composer: some View {
    VStack(spacing: 9) {
      HStack {
        Menu("Saved layouts") {
          ForEach(layouts, id: \.name) { l in
            Button(l.name) {
              draft = l
              originalName = l.name
              openMissing = false
            }
          }
        }.disabled(layouts.isEmpty)
        TextField("Layout name", text: $draft.name).textFieldStyle(.roundedBorder)
        Button("New") { clear() }
        Button("Delete") {
          layouts.removeAll { $0.name == originalName }
          persist()
          clear()
        }.disabled(originalName == nil)
      }
      HStack {
        stylePicker($draft.style)
        Menu("Add app") {
          ForEach(Set(choices.map { $0.slot.app }).sorted(), id: \.self) { id in
            Button(appName(id)) { add(id) }.disabled(draft.apps.contains(id))
          }
          Button("Choose application…") { addApplication() }
        }.disabled(draft.apps.count >= 6)
      }
      HStack(spacing: 16) {
        GeometryReader { proxy in
          let bounds = CGRect(origin: .zero, size: proxy.size)
          let frames = Arrange.split(
            draft.apps.count, in: bounds, style: draft.style, zones: draft.zones)
          ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.06))
            if frames.isEmpty {
              Text("Choose two to six apps. Custom zones fit up to three.").padding()
                .multilineTextAlignment(.center)
            }
            ForEach(frames.indices, id: \.self) { i in
              let r = frames[i]
              RoundedRectangle(cornerRadius: 7).fill(Color.blue.gradient)
                .overlay(
                  Text(appName(draft.apps[i])).lineLimit(1).foregroundStyle(.white).padding(
                    .horizontal, 4)
                )
                .frame(width: max(1, r.width - 4), height: max(1, r.height - 4)).position(
                  x: r.midX, y: r.midY)
            }
          }
        }
        ScrollView {
          ForEach(draft.apps, id: \.self) { id in
            HStack {
              Text(appName(id)).lineLimit(1)
              Spacer()
              Button {
                if let i = draft.apps.firstIndex(of: id), i > 0 { draft.apps.swapAt(i, i - 1) }
              } label: {
                Image(systemName: "arrow.up")
              }.disabled(draft.apps.first == id).accessibilityLabel(Text("Move up"))
              Button {
                draft.apps.removeAll { $0 == id }
              } label: {
                Image(systemName: "minus.circle")
              }.accessibilityLabel(Text("Remove"))
            }
          }
        }.frame(width: 195)
      }
      if draft.style == .custom {
        Button("Use current Studio zones") { draft.zones = savedZones() }
      }
      HStack {
        Toggle("Launch missing apps", isOn: $openMissing)
        Spacer()
        Button("Save") {
          layouts.removeAll { $0.name == originalName }
          layouts.append(draft)
          originalName = draft.name
          persist()
          message = tr("Saved")
        }.disabled(
          !draft.valid || layouts.contains { $0.name == draft.name && $0.name != originalName })
        Button("Apply") {
          guard let display else { return }
          busy = true
          message = tr("Arranging…")
          controller.launch(draft, on: display, openMissing: openMissing) { count, total in
            busy = false
            message = controller.placementMessage(count, total)
          }
        }.buttonStyle(.borderedProminent).disabled(!draft.valid || busy)
      }
    }.disabled(busy)
  }
}
