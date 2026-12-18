import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

nonisolated enum PanelLayout: String, CaseIterable, Sendable {
  case horizontal, vertical

  var positions: [PanelPosition] {
    switch self {
    case .horizontal: [.center, .top, .bottom]
    case .vertical: [.center, .left, .right]
    }
  }
}

nonisolated enum PanelPosition: String, CaseIterable, Sendable {
  case center, top, bottom, left, right
}

/// Resolve stored preferences once per presentation. Older versions could
/// leave a side in the horizontal position key, even before layouts existed.
nonisolated struct PanelPlacement: Equatable, Sendable {
  let layout: PanelLayout
  let position: PanelPosition

  init(layout: PanelLayout, position: PanelPosition) {
    self.layout = layout
    self.position = layout.positions.contains(position) ? position : .center
  }

  var defaultSize: CGSize {
    switch layout {
    case .horizontal:
      position == .center ? CGSize(width: 912, height: 346) : CGSize(width: 1140, height: 322)
    case .vertical:
      position == .center ? CGSize(width: 456, height: 652) : CGSize(width: 420, height: 760)
    }
  }

  var minimumSize: CGSize {
    switch layout {
    case .horizontal: CGSize(width: 380, height: 270)
    case .vertical: CGSize(width: 340, height: 360)
    }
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
    let x = switch position {
    case .left: bounds.minX
    case .right: bounds.maxX - width
    default: bounds.midX - width / 2
    }
    let y = switch position {
    case .bottom: bounds.minY
    case .top: bounds.maxY - height
    default: bounds.midY - height / 2
    }
    return CGRect(x: x, y: y, width: width, height: height)
  }

  /// Position a child window without changing the history viewport. Left/right
  /// are physical sides in AppKit coordinates, independent of reading direction.
  func previewFrame(beside panel: CGRect, in screen: CGRect, preferLeft: Bool) -> CGRect {
    let gap: CGFloat = 8
    // A narrow margin can use part of the gap before the window changes sides.
    let left = panel.minX - screen.minX
    let right = screen.maxX - panel.maxX
    let above = screen.maxY - panel.maxY - gap
    let below = panel.minY - screen.minY - gap
    let width = min(400, screen.width)
    let height = min(384, screen.height)
    let minWidth = min(280, width)
    let verticalSpace = max(above, below)
    let fitsVertically = verticalSpace >= 128

    func bounded(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> CGRect {
      CGRect(x: max(screen.minX, min(x, screen.maxX - width)),
             y: max(screen.minY, min(y, screen.maxY - height)),
             width: width, height: height)
    }

    // On a short display the inspector can place the preview beside its metadata.
    if max(left, right) < minWidth, layout == .horizontal || fitsVertically {
      let h = min(height, fitsVertically ? verticalSpace : 200)
      let y = above >= below ? panel.maxY + gap : panel.minY - gap - h
      return bounded(x: panel.maxX - width, y: y, width: width, height: h)
    }

    let useLeft: Bool
    if min(left, right) >= minWidth {
      useLeft = layout == .vertical && preferLeft
    } else {
      useLeft = left > right
    }
    let w = min(width, max(minWidth, (useLeft ? left : right) - gap))
    return bounded(x: useLeft ? panel.minX - gap - w : panel.maxX + gap, y: panel.midY - height / 2,
                   width: w, height: height)
  }

  /// SwiftUI moves the clipped surface, never the window or its layout.
  func hiddenOffset(for size: CGSize) -> CGSize {
    switch position {
    case .center: .zero
    case .bottom: CGSize(width: 0, height: size.height)
    case .top: CGSize(width: 0, height: -size.height)
    case .left: CGSize(width: -size.width, height: 0)
    case .right: CGSize(width: size.width, height: 0)
    }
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
