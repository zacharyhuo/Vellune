import Defaults
import SwiftUI

struct CardSurface: ViewModifier {
  @Default(.glassEnabled) private var glass
  @Environment(\.accessibilityReduceTransparency) private var reduced
  @Environment(\.colorScheme) private var scheme
  @Environment(\.colorSchemeContrast) private var contrast
  let selected: Bool

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: 17, style: .continuous)
  }

  func body(content: Content) -> some View {
    content
      .background {
        if glass && !reduced {
          if #available(macOS 26.0, *) {
            Color.clear.glassEffect(.regular, in: shape)
              .overlay { shape.fill(Color(nsColor: .controlBackgroundColor).opacity(scheme == .dark ? 0.18 : 0.42)) }
          } else {
            shape.fill(.regularMaterial)
          }
        } else {
          shape.fill(Color(nsColor: .controlBackgroundColor))
        }
      }
      .overlay {
        if selected {
          shape.strokeBorder(.tint, lineWidth: contrast == .increased ? 3 : 2)
        } else {
          shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.35 : 0.10), lineWidth: 1)
        }
      }
      .contentShape(shape)
  }
}
