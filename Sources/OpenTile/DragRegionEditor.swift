import Layout
import SwiftUI

extension DragRegion {
  var label: String {
    switch self {
    case .topLeft: return tr("Top edge · left third")
    case .top: return tr("Top edge · center third")
    case .topRight: return tr("Top edge · right third")
    case .left: return tr("Left edge")
    case .right: return tr("Right edge")
    case .bottomLeft: return tr("Bottom edge · left third")
    case .bottom: return tr("Bottom edge · center third")
    case .bottomRight: return tr("Bottom edge · right third")
    }
  }
  var symbol: String {
    switch self {
    case .topLeft, .top, .topRight: return "arrow.up"
    case .left: return "arrow.left"
    case .right: return "arrow.right"
    case .bottomLeft, .bottom, .bottomRight: return "arrow.down"
    }
  }
}

extension DragDestination {
  var label: String {
    switch self {
    case .off: return tr("Don’t snap")
    case .tile(.nw): return tr("Top-left quarter")
    case .tile(.ne): return tr("Top-right quarter")
    case .tile(.sw): return tr("Bottom-left quarter")
    case .tile(.se): return tr("Bottom-right quarter")
    case .tile(.centerColumn): return tr("Center third")
    case .tile(.west): return tr("Left third")
    case .tile(.east): return tr("Right third")
    case .tile(let tile): return tr(tile.rawValue)
    case .zone(let number): return tr("Zone \(number)")
    }
  }
}

struct DragRegionEditor: View {
  static let size = CGSize(width: 700, height: 492)
  @State private var selection: DragRegion = .bottomLeft
  @State private var regions = controller.dragRegions
  @State private var confirmReset = false
  @AppStorage("lastAccessCheck") private var authorized = false
  @AppStorage("disableDrag") private var disabled = false
  @State private var shiftLayout = controller.shiftLayout
  @State private var shiftMode = controller.shiftMode
  @State var showingShift = false
  let fromSettings: Bool
  private var destination: DragDestination { regions[selection] }
  private var depth: Int { regions.depth(for: selection) }
  private var depthValue: Binding<Int> {
    Binding(get: { depth }, set: { regions.setDepth($0, for: selection) })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 10) {
        Image(systemName: "rectangle.dashed").font(.title2).foregroundStyle(.blue)
        Text("Drag regions").font(.system(size: 21, weight: .bold, design: .rounded))
        Spacer()
        Picker("Drag gesture", selection: $showingShift) {
          Text("Edges").tag(false)
          Text("⇧ Shift").tag(true)
        }.pickerStyle(.segmented).labelsHidden().frame(width: 182)
          .accessibilityIdentifier("regions.gesture")
        Spacer()
        Toggle(
          "Snap when dragging",
          isOn: Binding(get: { !disabled }, set: { controller.setDragEnabled($0) })
        )
        .toggleStyle(.switch).controlSize(.small).accessibilityIdentifier("regions.enabled")
      }
      if showingShift {
        ShiftLayoutEditor(layout: $shiftLayout, mode: $shiftMode)
      } else {
        edgeEditor
      }
      if !authorized {
        HStack {
          Label("Allow window control to snap.", systemImage: "lock")
            .foregroundStyle(.secondary)
          Spacer()
          WindowControlSettingsButton()
          Button("Request access") { controller.authorize() }
        }
      } else if disabled {
        Label("Snapping is off. Your assignments are saved.", systemImage: "pause.circle")
          .foregroundStyle(.secondary)
      } else {
        Label("Changes apply immediately to all displays.", systemImage: "checkmark.circle")
          .foregroundStyle(.secondary)
      }
      Divider()
      HStack {
        if showingShift {
          Button("Reset dividers") { shiftLayout = ShiftLayout(shiftLayout.preset) }
            .disabled(shiftMode != .regions || shiftLayout == ShiftLayout(shiftLayout.preset))
            .accessibilityIdentifier("shift.reset")
        } else {
          Button("Reset region") { regions.reset(selection) }.disabled(
            regions[selection] == .tile(selection.defaultTile) && depth == DragRegion.defaultDepth)
          Button("Reset all…") { confirmReset = true }.disabled(regions == DragRegions())
        }
        Spacer()
        Button("Done") { finish() }.keyboardShortcut(.cancelAction).buttonStyle(.borderedProminent)
      }
    }.padding(.horizontal, 24).padding(.bottom, 20).padding(.top, 12)
      .frame(width: Self.size.width, height: Self.size.height)
      .background(Color(nsColor: .windowBackgroundColor))
      .onChange(of: shiftLayout) { controller.saveShiftLayout($0) }
      .onChange(of: shiftMode) { controller.saveShiftMode($0) }
      .onChange(of: regions) { controller.saveDragRegions($0) }
      .alert("Reset all eight drag regions?", isPresented: $confirmReset) {
        Button("Reset", role: .destructive) { regions = DragRegions() }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text(
          "Restore the default actions and edge depths. Your Studio zones will stay unchanged."
        )
      }
  }

  @ViewBuilder private var edgeEditor: some View {
    Text("The top and bottom edges are split into thirds. Select a region to change its action.")
      .foregroundStyle(.secondary)
    HStack(spacing: 22) {
      VStack(spacing: 7) {
        RegionDiagram(regions: regions, selection: $selection, zones: savedZones())
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 7) {
            selectedRegion
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            Text(destination.label).fontWeight(.semibold)
          }.fixedSize()
          VStack(spacing: 2) {
            selectedRegion
            Text(destination.label).fontWeight(.semibold)
          }
        }.frame(height: 36)
      }.frame(width: 342)
      VStack(alignment: .leading, spacing: 11) {
        Text("Drag to").foregroundStyle(.secondary).font(.subheadline)
        Picker("Drag to", selection: $selection) {
          ForEach(DragRegion.allCases, id: \.self) { r in Text(r.label).tag(r) }
        }.labelsHidden().frame(maxWidth: .infinity).accessibilityIdentifier("regions.trigger")
        Text("Snap to").foregroundStyle(.secondary).font(.subheadline)
        destinationMenu
        Divider().padding(.vertical, 3)
        HStack {
          Text("Edge depth").fontWeight(.medium)
          Spacer()
          Text("\(depth) pt").monospacedDigit().foregroundStyle(.secondary)
          Stepper(value: depthValue, in: DragRegion.depthRange) {
            Text("Edge depth")
          }.labelsHidden().controlSize(.small).accessibilityIdentifier("regions.stepper").id(
            selection)
        }
        let range = DragRegion.depthRange
        Slider(
          value: Binding(
            get: { Double(depth) }, set: { regions.setDepth(Int($0.rounded()), for: selection) }),
          in: Double(range.lowerBound)...Double(range.upperBound)
        )
        .accessibilityLabel(Text("Edge depth"))
        .accessibilityValue(Text("\(depth) pt")).accessibilityIdentifier("regions.size").id(
          selection)
        Text("How close the pointer must get to this screen edge.")
          .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
      }.frame(maxWidth: .infinity, alignment: .leading)
    }.frame(maxHeight: .infinity)
  }

  private var selectedRegion: some View {
    HStack(spacing: 7) {
      Image(systemName: selection.symbol).foregroundStyle(.blue)
      Text(selection.label)
    }
  }

  private func finish() {
    controller.saveDragRegions(regions)
    controller.saveShiftLayout(shiftLayout)
    controller.saveShiftMode(shiftMode)
    if fromSettings { controller.showSettings() } else { controller.panel?.close() }
  }

  private var destinationMenu: some View {
    Menu {
      choice(.off)
      Divider()
      choice(.tile(.fill))
      choice(.tile(.center))
      Divider()
      group("Halves", [.left, .right, .top, .bottom])
      group("Quarters", [.nw, .ne, .sw, .se])
      group("Columns", [.west, .centerColumn, .east, .wideLeft, .wideRight])
      group("Rows", [.upper, .middle, .lower, .upperTwo, .lowerTwo, .lowerLeft, .lowerRight])
      group("Sixths", [.first, .second, .third, .fourth, .fifth, .sixth])
      Menu("Studio zones") { ForEach(1...3, id: \.self) { choice(.zone($0)) } }
    } label: {
      HStack {
        Text(destination.label).lineLimit(1).minimumScaleFactor(0.8)
        Spacer()
      }
    }.frame(maxWidth: .infinity).accessibilityLabel(Text("Snap to")).accessibilityValue(
      Text(destination.label)
    )
    .accessibilityIdentifier("regions.destination")
  }
  private func group(_ title: LocalizedStringKey, _ tiles: [Tile]) -> some View {
    Menu(title) { ForEach(tiles, id: \.self) { choice(.tile($0)) } }
  }
  private func choice(_ action: DragDestination) -> some View {
    Button {
      regions[selection] = action
    } label: {
      if action == destination {
        Label(action.label, systemImage: "checkmark")
      } else {
        Text(action.label)
      }
    }.accessibilityIdentifier("regions.target." + action.key)
  }
}

private struct RegionDiagram: View {
  let regions: DragRegions
  @Binding var selection: DragRegion
  let zones: [Zone]

  // Keep the edge buttons large enough to click even at a 2-point depth.
  private func thickness(_ region: DragRegion) -> CGFloat {
    let range = DragRegion.depthRange
    let ratio =
      CGFloat(regions.depth(for: region) - range.lowerBound)
      / CGFloat(range.upperBound - range.lowerBound)
    return 32 + 12 * ratio
  }
  private func button(_ region: DragRegion) -> some View {
    let active = region == selection
    let vertical = region == .left || region == .right
    let side = thickness(region)
    let icons = vertical ? AnyLayout(VStackLayout(spacing: 7)) : AnyLayout(HStackLayout(spacing: 8))
    return Button {
      selection = region
    } label: {
      icons {
        Image(systemName: regions[region] == .off ? "minus" : region.symbol)
          .font(.system(size: 14, weight: .semibold))
        switch regions[region] {
        case .tile(let tile):
          MiniLayout(tile: tile, zone: nil, selected: active)
        case .zone(let index):
          if zones.indices.contains(index - 1) {
            MiniLayout(tile: nil, zone: zones[index - 1], selected: active)
          }
        case .off: EmptyView()
        }
      }
      .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
      .foregroundStyle(
        active ? Color.white : (regions[region] == .off ? Color.secondary : Color.blue)
      )
      .background(
        active ? Color.blue : Color.blue.opacity(0.105), in: RoundedRectangle(cornerRadius: 7)
      )
      .contentShape(Rectangle())
    }.buttonStyle(.plain)
      .frame(width: vertical ? side : nil, height: vertical ? nil : side)
      .help(region.label + " → " + regions[region].label)
      .accessibilityLabel(Text(region.label)).accessibilityValue(Text(regions[region].label))
      .accessibilityAddTraits(active ? .isSelected : [])
      .accessibilityIdentifier("regions." + region.rawValue)
  }

  var body: some View {
    VStack(spacing: 5) {
      HStack(alignment: .top, spacing: 5) {
        button(.topLeft)
        button(.top)
        button(.topRight)
      }
      HStack(spacing: 5) {
        button(.left)
        GeometryReader { proxy in
          let screen = CGRect(origin: .zero, size: proxy.size)
          let region = regions[selection]
          let original = screen.insetBy(dx: screen.width * 0.21, dy: screen.height * 0.21)
          ZStack {
            RoundedRectangle(cornerRadius: 7).fill(Color.secondary.opacity(0.1))
            if let rect = region.frame(in: screen, original: original, zones: zones, gap: 0) {
              RoundedRectangle(cornerRadius: 5)
                .fill(
                  LinearGradient(
                    colors: [
                      Color(red: 0.10, green: 0.75, blue: 0.98),
                      Color(red: 0.15, green: 0.36, blue: 0.97),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(.white.opacity(0.25)))
                .frame(width: max(1, rect.width - 4), height: max(1, rect.height - 4))
                .position(x: rect.midX, y: rect.midY)
            } else {
              Image(systemName: "nosign").font(.title2).foregroundStyle(.secondary)
            }
          }
        }.accessibilityHidden(true)
        button(.right)
      }
      HStack(alignment: .bottom, spacing: 5) {
        button(.bottomLeft)
        button(.bottom)
        button(.bottomRight)
      }
    }.padding(7).frame(width: 342, height: 216)
      .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 15))
      .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.primary.opacity(0.13), lineWidth: 1))
  }
}
