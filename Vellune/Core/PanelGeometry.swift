import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

nonisolated enum PanelPlacement: String, CaseIterable, Sendable {
  case center, top, bottom

  var defaultSize: CGSize {
    switch self {
    case .center: CGSize(width: 912, height: 346)
    case .bottom, .top: CGSize(width: 1140, height: 322)
    }
  }

  var minimumSize: CGSize {
    CGSize(width: 380, height: 270)
  }

  /// AppKit coordinates are in points with the origin at the lower left.
  /// Use the selected display's visibleFrame, including its (possibly negative) origin.
  func frame(in screen: CGRect, preferred: CGSize, inset: CGFloat = 12) -> CGRect {
    let bounds = screen.insetBy(
      dx: max(0, min(inset, (screen.width - minimumSize.width) / 2)),
      dy: max(0, min(inset, (screen.height - minimumSize.height) / 2))
    )
    let width = min(bounds.width, max(minimumSize.width, preferred.width))
    let height = min(bounds.height, max(minimumSize.height, preferred.height))
    let y = switch self {
    case .center: bounds.midY - height / 2
    case .bottom: bounds.minY
    case .top: bounds.maxY - height
    }
    return CGRect(x: bounds.midX - width / 2, y: y, width: width, height: height)
  }

  /// Move the content inside the window's clip, never across to another display.
  func hiddenOffset(for size: CGSize) -> CGSize {
    switch self {
    case .center: .zero
    case .bottom: CGSize(width: 0, height: size.height)
    case .top: CGSize(width: 0, height: -size.height)
    }
  }
}

/// Only a card crossing the viewport edge should fade. Measuring the row
/// as a whole avoids accumulating subpixel rounding over a long history.
nonisolated struct CardRowGeometry: Equatable, Sendable {
  static let spacing: CGFloat = 12
  let leadingFade: CGFloat
  let trailingFade: CGFloat

  init(visible: CGRect = .zero, contentWidth: CGFloat = 0, cardCount: Int = 0) {
    let overflow = max(0, contentWidth - visible.width)
    let offset = min(overflow, max(0, visible.minX))
    let step = (contentWidth + Self.spacing) / CGFloat(max(1, cardCount))
    let limit = min(24, visible.width / 2)

    // The nearest multiple of the step is where a full card lines up
    // with this edge, including after a keyboard jump in either direction.
    func fade(_ hidden: CGFloat) -> CGFloat {
      min(limit, abs(hidden.remainder(dividingBy: step)).rounded(.down))
    }
    leadingFade = fade(offset)
    trailingFade = fade(overflow - offset)
  }
}

/// Keep the group on the panel centerline. Only the insets flex. Use
/// off-center space before allowing the strip to scroll.
nonisolated struct TabStripGeometry {
  let leading: CGFloat
  let width: CGFloat
  let widths: [CGFloat]

  init(labels: [CGFloat], viewport: CGFloat, center: CGFloat) {
    // Extra-large AppKit tabs have a 42-point minimum hit target. Spread
    // the 3-point gaps across the segments so their native edges still meet.
    let count = CGFloat(labels.count)
    let gap = labels.isEmpty ? 0 : 3 * (count - 1) / count
    let compact = labels.map { max(42, $0 + gap + 14) }
    let ideal = labels.map { max(42, $0 + gap + 26) }
    let minimum = compact.reduce(0, +)
    let maximum = ideal.reduce(0, +)
    let centeredWidth = 2 * min(center, viewport - center)
    width = min(maximum, max(minimum, centeredWidth))
    let fraction = maximum > minimum ? (width - minimum) / (maximum - minimum) : 0
    widths = zip(compact, ideal).map { $0 + ($1 - $0) * fraction }
    leading = max(0, min(center - width / 2, viewport - width))
  }

  func offset(for index: Int, in viewport: CGFloat) -> CGFloat {
    guard widths.indices.contains(index), width > viewport else { return 0 }
    let middle = widths.prefix(index).reduce(0, +) + widths[index] / 2
    return min(width - viewport, max(0, middle - viewport / 2))
  }
}
