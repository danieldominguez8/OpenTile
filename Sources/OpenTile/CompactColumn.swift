import Layout
import SwiftUI

struct MiniLayout: View {
  let tile: Tile?
  let zone: Zone?
  var selected = false
  var body: some View {
    let box = CGRect(x: 2, y: 2, width: 20, height: 12)
    let area = zone?.frame(in: box) ?? tile?.frame(in: box) ?? box
    ZStack {
      RoundedRectangle(cornerRadius: 3)
        .strokeBorder((selected ? Color.white : .blue).opacity(0.65), lineWidth: 1)
      RoundedRectangle(cornerRadius: 1.3).fill(
        LinearGradient(
          colors: selected ? [.white, .white] : [.cyan, .blue],
          startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .frame(width: max(2, area.width), height: max(2, area.height))
      .position(x: area.midX, y: zone == nil ? 16 - area.midY : area.midY)
    }.frame(width: 24, height: 16).accessibilityHidden(true)
  }
}

private struct ColumnRow: View {
  let title: String
  var symbol: String?
  var tile: Tile?
  var zone: Zone?
  var hint = ""
  var expanded: Bool?
  var checked: Bool?
  let run: () -> Void
  @State private var active = false
  @AppStorage("roomyMenu") var roomy = false
  var body: some View {
    Button(action: run) {
      HStack(spacing: 10) {
        if let symbol {
          Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(.blue)
            .frame(width: 24).accessibilityHidden(true)
        } else {
          MiniLayout(tile: tile, zone: zone)
        }
        Text(title).lineLimit(1).minimumScaleFactor(0.82)
        Spacer(minLength: 2)
        if let expanded {
          Image(systemName: expanded ? "chevron.down" : "chevron.right").font(
            .system(size: 10, weight: .bold)
          ).foregroundStyle(.secondary)
        } else if let checked {
          Image(systemName: checked ? "checkmark.circle.fill" : "circle").foregroundStyle(
            checked ? Color.blue : .secondary)
        } else if !hint.isEmpty {
          Text(hint).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
        }
      }.font(.system(size: 13, weight: .medium)).padding(.horizontal, 9).frame(
        height: roomy ? 32 : 24
      )
      .background(
        active ? Color.blue.opacity(0.17) : .clear, in: RoundedRectangle(cornerRadius: 6)
      )
      .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel(Text(title))
      .accessibilityValue(
        Text(
          checked.map { $0 ? tr("On") : tr("Off") } ?? expanded.map {
            $0 ? tr("Expanded") : tr("Collapsed")
          } ?? hint)
      )
      .onHover { inside in
        active = inside
        if let tile { controller.hover(tile, active: inside) }
      }.onDisappear { if let tile { controller.hover(tile, active: false) } }
  }
}

struct CompactColumn: View {
  @State private var openGroup: String?
  @State private var snap = controller.toggle.state == .on
  private let zones = savedZones()
  private let order = TileMenuOrder(raw: prefs.string(forKey: "menuOrder") ?? "")
  private func regular(_ list: [Tile]) -> [Tile] {
    list.filter { order.visible.contains($0) && !order.favorites.contains($0) }
  }
  @ViewBuilder private func section(_ list: [Tile]) -> some View {
    let filtered = regular(list)
    if !filtered.isEmpty {
      divider
      layouts(filtered)
    }
  }
  private var divider: some View { Divider().padding(.vertical, 4).padding(.horizontal, 7) }
  private func key(_ i: Int) -> String {
    controller.keys[i] == nil ? "" : controller.bindings[i].title
  }
  private func layouts(_ tiles: [Tile]) -> some View {
    ForEach(tiles, id: \.self) { tile in
      let i = Tile.allCases.firstIndex(of: tile)!
      ColumnRow(
        title: tr(tile.rawValue), symbol: tile == .restore ? "arrow.uturn.backward" : nil,
        tile: tile, hint: key(i)
      ) { controller.performTile(i) }
    }
  }
  private func action(_ a: Action, _ icon: String? = nil) -> some View {
    let i = Tile.allCases.count + 1 + a.rawValue
    let z = a.rawValue - Action.zone1.rawValue
    return ColumnRow(
      title: tr(a.title), symbol: icon, zone: zones.indices.contains(z) ? zones[z] : nil,
      hint: key(i)
    ) { controller.performTile(i) }
  }
  private func group<Content: View>(
    _ title: String, _ icon: String, _ proxy: ScrollViewProxy, @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(spacing: 0) {
      ColumnRow(title: tr(title), symbol: icon, expanded: openGroup == title) {
        openGroup = openGroup == title ? nil : title
        if openGroup != nil { DispatchQueue.main.async { proxy.scrollTo(title, anchor: .center) } }
      }
      if openGroup == title {
        VStack(spacing: 0) { content() }.padding(.leading, 12).padding(.vertical, 3)
          .background(Color.blue.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
      }
    }.id(title)
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 7) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 28, height: 28)
        Text("OpenTile").font(.system(size: 15, weight: .bold, design: .rounded))
        Spacer()
        Button {
          controller.showSettings()
        } label: {
          Image(systemName: "gearshape").font(.system(size: 15)).frame(width: 24, height: 24)
        }.buttonStyle(.plain).accessibilityLabel(Text("Settings"))
      }.padding(.horizontal, 14).frame(height: 42)
      Divider()
      ScrollViewReader { proxy in
        ScrollView {
          VStack(spacing: 0) {
            ColumnRow(
              title: tr("Layout picker…"), symbol: "square.grid.2x2", hint: key(Tile.allCases.count)
            ) { controller.showPicker() }
            ColumnRow(title: tr("Drag regions…"), symbol: "rectangle.dashed") {
              controller.showDragRegions()
            }
            ColumnRow(title: tr("Tools"), symbol: "wand.and.stars") { controller.showTools() }
            if !order.favorites.isEmpty {
              divider
              Label("Favorites", systemImage: "star.fill").foregroundStyle(.secondary).font(
                .caption
              ).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 10)
              layouts(order.favorites)
            }
            group("Window actions", "arrow.left.arrow.right", proxy) {
              action(.previous, "arrow.left.to.line")
              action(.next, "arrow.right.to.line")
              action(.swap, "arrow.triangle.swap")
              action(.undo, "arrow.uturn.backward")
              action(.focusMode, "moon")
              ColumnRow(title: tr("Rescue windows"), symbol: "lifepreserver") {
                controller.quick(.rescue)
              }
              ColumnRow(title: tr("Fill free space"), symbol: "rectangle.expand.vertical") {
                controller.quick(.fill)
              }
              ColumnRow(title: tr("Move to pointer display"), symbol: "cursorarrow") {
                controller.quick(.teleport)
              }
              ColumnRow(title: tr("Gather windows"), symbol: "rectangle.on.rectangle") {
                controller.quick(.gather)
              }
              ColumnRow(title: tr("Rotate displays"), symbol: "arrow.triangle.2.circlepath") {
                controller.quick(.rotate)
              }
            }
            section([.left, .right, .top, .bottom])
            section([.nw, .ne, .sw, .se])
            section([.upper, .middle, .lower])
            section([.upperTwo, .lowerTwo, .lowerLeft, .lowerRight])
            if !regular([.west, .centerColumn, .east, .wideLeft, .wideRight]).isEmpty {
              group("Columns", "rectangle.split.3x1", proxy) {
                layouts(regular([.west, .centerColumn, .east, .wideLeft, .wideRight]))
              }
            }
            if !regular([.first, .second, .third, .fourth, .fifth, .sixth]).isEmpty {
              group("Sixths", "square.grid.3x2", proxy) {
                layouts(regular([.first, .second, .third, .fourth, .fifth, .sixth]))
              }
            }
            group("Custom zones", "square.dashed", proxy) {
              action(.zone1)
              action(.zone2)
              action(.zone3)
            }
            section([.fill, .restore, .center])
            divider
            ColumnRow(title: tr("Workspaces…"), symbol: "macwindow.on.rectangle") {
              controller.showSpaces()
            }
            ColumnRow(title: tr("Shortcuts"), symbol: "keyboard") { controller.showKeys() }
            ColumnRow(title: tr("Studio"), symbol: "slider.horizontal.3") { controller.show(4) }
            ColumnRow(title: tr("Settings…"), symbol: "gearshape", hint: "⌘,") {
              controller.showSettings()
            }
            divider
            ColumnRow(
              title: tr("Snap when dragging"), symbol: "rectangle.and.hand.point.up.left",
              checked: snap
            ) {
              controller.changeDrag()
              snap = controller.toggle.state == .on
            }
            ColumnRow(title: tr("Getting started…"), symbol: "questionmark.circle") {
              controller.welcome()
            }
            ColumnRow(title: tr("Quit OpenTile"), symbol: "power", hint: "⌘Q") {
              NSApp.terminate(nil)
            }
          }.padding(.horizontal, 7).padding(.vertical, 5)
        }
      }
    }.background(.regularMaterial)
  }
}
