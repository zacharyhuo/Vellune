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

/// Keep the group on the panel centerline. Only the insets flex. Use
/// off-center space before allowing the strip to scroll.
nonisolated struct TabStripGeometry {
  static let spacing: CGFloat = 3
  let leading: CGFloat
  let inset: CGFloat
  let widths: [CGFloat]
  let contentWidth: CGFloat

  init(labels: [CGFloat], viewport: CGFloat, center: CGFloat, minimumSegmentWidth: CGFloat = 0) {
    let count = CGFloat(labels.count)
    let gap = Self.spacing * max(0, count - 1) / max(1, count)
    // AppKit enforces its own minimum even on a one-character tab. Only
    // distribute the space that each segment can actually give up.
    let minimum = labels.map { max(minimumSegmentWidth, $0 + gap + 14) }
    let ideal = labels.map { max(minimumSegmentWidth, $0 + gap + 26) }
    let compact = minimum.reduce(0, +)
    let flexible = ideal.reduce(0, +) - compact
    let centeredWidth = 2 * min(center, viewport - center)
    let fraction = flexible > 0 ? min(1, max(0, (centeredWidth - compact) / flexible)) : 0
    inset = 7 + 6 * fraction
    widths = zip(minimum, ideal).map { $0 + ($1 - $0) * fraction }
    let row = compact + flexible * fraction
    leading = max(0, min(center - row / 2, viewport - row))
    contentWidth = max(viewport, row)
  }

  func offset(for index: Int, in viewport: CGFloat) -> CGFloat {
    guard widths.indices.contains(index), contentWidth > viewport else { return 0 }
    let middle = widths.prefix(index).reduce(0, +) + widths[index] / 2
    return min(contentWidth - viewport, max(0, middle - viewport / 2))
  }
}
