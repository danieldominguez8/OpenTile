import Layout
import SwiftUI

/// A single transparent, click-through panel covers the usable display.
/// Only the selected region has a solid blue outline and release hint.
struct ShiftOverlay: View {
  let layout: ShiftLayout
  let active: Int
  let gap: CGFloat

  var body: some View {
    GeometryReader { proxy in
      let cells = layout.frames(in: CGRect(origin: .zero, size: proxy.size), gap: gap)
      ZStack(alignment: .topLeading) {
        ForEach(cells.indices, id: \.self) { index in
          let frame = cells[index]
          let selected = index == active
          let blue = Color(red: 0.15, green: 0.64, blue: 1)
          let sky = Color(red: 0.49, green: 0.82, blue: 1)
          let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
          shape
            .fill(selected ? blue.opacity(0.35) : sky.opacity(0.17))
            .overlay(
              shape.strokeBorder(
                selected ? blue : sky.opacity(0.85), lineWidth: selected ? 3.5 : 1.5)
            )
            .overlay {
              if frame.width > 52 && frame.height > 50 {
                HStack(spacing: 9) {
                  Text("\(index + 1)").font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                  if selected && frame.width >= 285 {
                    Divider().frame(height: 15).overlay(.white.opacity(0.5))
                    Text("Release Shift to snap").font(.system(size: 14, weight: .semibold))
                      .lineLimit(1)
                  }
                }
                .foregroundStyle(selected ? .white : Color(red: 0.04, green: 0.26, blue: 0.5))
                .padding(.horizontal, 13).frame(minWidth: 36, minHeight: 36)
                .background(
                  selected ? Color(red: 0.01, green: 0.38, blue: 0.84) : Color.white.opacity(0.84),
                  in: Capsule()
                )
                .shadow(color: .black.opacity(0.09), radius: 4, y: 1)
              }
            }
            .padding(gap > 0 ? 0 : 4)
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
        }
      }
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
}
