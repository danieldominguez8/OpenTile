import Layout
import SwiftUI

extension ShiftLayout.Preset {
  var title: String {
    switch self {
    case .quarters: return tr("Four quarters")
    case .columns: return tr("Two columns")
    case .rows: return tr("Two rows")
    case .thirds: return tr("Three columns")
    case .threeRows: return tr("Three rows")
    case .sixths: return tr("Sixths")
    case .mainLeft: return tr("Left + two stacked")
    case .mainRight: return tr("Right + two stacked")
    }
  }
}

extension ShiftLayout.Divider {
  var title: String {
    switch self {
    case .vertical: return tr("Column divider")
    case .secondVertical: return tr("Second column divider")
    case .horizontal: return tr("Row divider")
    case .secondHorizontal: return tr("Second row divider")
    }
  }
}

struct ShiftLayoutEditor: View {
  @Binding var layout: ShiftLayout
  @Binding var mode: ShiftMode

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(instructions).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 22) {
        VStack(spacing: 12) {
          ShiftDiagram(layout: $layout)
            .padding(6).frame(width: 350, height: 220)
            .background(
              Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 15)
            )
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.primary.opacity(0.12)))
          Label("Drag the handles to resize regions.", systemImage: "arrow.left.and.right")
            .font(.callout).foregroundStyle(.secondary)
        }.disabled(mode != .regions).opacity(mode == .regions ? 1 : 0.46)
        VStack(alignment: .leading, spacing: 12) {
          Picker("Shift action", selection: $mode) {
            ForEach(ShiftMode.allCases, id: \.self) { option in
              Text(option.title).tag(option)
            }
          }.accessibilityIdentifier("shift.mode")
          Divider()
          VStack(alignment: .leading, spacing: 10) {
            HStack {
              Text("Layout").fontWeight(.medium)
              Spacer()
              Text(layout.preset.title).foregroundStyle(.secondary)
            }
            LazyVGrid(
              columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 4), spacing: 7
            ) {
              ForEach(ShiftLayout.Preset.allCases, id: \.self) { preset in
                presetButton(preset)
              }
            }
            Divider()
            ForEach(layout.dividers, id: \.self) { divider in
              let value = Binding(
                get: { layout.percentage(divider) },
                set: { layout.move(divider, to: CGFloat($0) / 100) })
              HStack {
                Text(divider.title).lineLimit(1).minimumScaleFactor(0.85)
                Spacer()
                Text("\(value.wrappedValue)%").monospacedDigit().foregroundStyle(.secondary)
                Stepper(divider.title, value: value, in: layout.percentageRange(for: divider))
                  .labelsHidden().controlSize(.small)
                  .accessibilityIdentifier("shift.divider.\(divider)")
              }
            }
          }.disabled(mode != .regions).opacity(mode == .regions ? 1 : 0.55)
        }.frame(maxWidth: .infinity, minHeight: 270, alignment: .topLeading)
      }.frame(maxHeight: .infinity)
    }
  }

  private var instructions: LocalizedStringKey {
    switch mode {
    case .regions:
      return
        "Hold Shift while dragging a window. Release Shift over the highlighted region to snap."
    case .palette:
      return
        "Hold Shift while dragging a window. Release the mouse over a layout in the floating palette."
    case .off:
      return
        "Shift actions are off. Your layout is saved and edge snapping still follows your settings."
    }
  }

  private func presetButton(_ preset: ShiftLayout.Preset) -> some View {
    let active = layout.preset == preset
    return Button {
      if !active { layout = ShiftLayout(preset) }
    } label: {
      ZStack(alignment: .topLeading) {
        let frames = ShiftLayout(preset).frames(in: CGRect(x: 0, y: 0, width: 40, height: 26))
        ForEach(frames.indices, id: \.self) { i in
          let r = frames[i]
          RoundedRectangle(cornerRadius: 2)
            .fill(active ? Color.white : Color.blue.opacity(0.72))
            .frame(width: r.width - 2, height: r.height - 2)
            .position(x: r.midX, y: r.midY)
        }
      }.frame(width: 40, height: 26)
        .frame(maxWidth: .infinity, minHeight: 41)
        .background(
          active ? Color.blue : Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
    }.buttonStyle(.plain).help(preset.title)
      .accessibilityLabel(Text(preset.title))
      .accessibilityAddTraits(active ? .isSelected : [])
      .accessibilityIdentifier("shift.preset." + preset.rawValue)
  }
}

/// Divider coordinates stay in the diagram's fixed coordinate space so a
/// moving handle doesn't feed its own translation back into the drag.
private struct ShiftDiagram: View {
  @Binding var layout: ShiftLayout
  @State private var dragging: ShiftLayout.Divider?

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let frames = layout.frames(in: CGRect(origin: .zero, size: size))
      ZStack(alignment: .topLeading) {
        ForEach(frames.indices, id: \.self) { index in
          let cell = frames[index]
          let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
          shape.fill(
            LinearGradient(
              colors: [Color.cyan.opacity(0.21), Color.blue.opacity(0.15)],
              startPoint: .topLeading, endPoint: .bottomTrailing)
          )
          .overlay(shape.strokeBorder(Color.blue.opacity(0.4)))
          .overlay(
            Text("\(index + 1)")
              .font(.system(size: 17, weight: .semibold, design: .rounded))
              .foregroundStyle(.blue)
          )
          .padding(3).frame(width: cell.width, height: cell.height)
          .position(x: cell.midX, y: cell.midY)
        }
        ForEach(layout.dividers, id: \.self) { divider in
          handle(divider, in: size)
        }
      }.coordinateSpace(name: "shiftDiagram")
    }.accessibilityHidden(true)
  }

  private func handle(_ divider: ShiftLayout.Divider, in size: CGSize) -> some View {
    let vertical = divider.isVertical
    let fraction = layout.fraction(divider)
    let span = layout.span(divider)
    let length = span.upperBound - span.lowerBound
    let middle = span.lowerBound + length * 0.5
    let offset = layout.handlePosition(divider) - middle
    return Color.clear
      .frame(
        width: vertical ? 17 : length * size.width, height: vertical ? length * size.height : 17
      )
      .overlay {
        Capsule().fill(Color.blue)
          .frame(width: vertical ? 17 : 34, height: vertical ? 34 : 17)
          .overlay(
            Image(systemName: vertical ? "arrow.left.and.right" : "arrow.up.and.down")
              .font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
          )
          .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
          .scaleEffect(dragging == divider ? 1.13 : 1)
          .offset(x: vertical ? 0 : size.width * offset, y: vertical ? size.height * offset : 0)
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 1, coordinateSpace: .named("shiftDiagram"))
          .onChanged { gesture in
            dragging = divider
            layout.move(
              divider,
              to: vertical ? gesture.location.x / size.width : gesture.location.y / size.height)
          }
          .onEnded { _ in dragging = nil }
      )
      .position(
        x: size.width * (vertical ? fraction : middle),
        y: size.height * (vertical ? middle : fraction))
  }
}
