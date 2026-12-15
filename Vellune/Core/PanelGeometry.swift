import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

nonisolated enum PanelPlacement: String, CaseIterable, Sendable {
  case center, bottom, top, left, right

  var isVertical: Bool { self == .left || self == .right }

  var defaultSize: CGSize {
    switch self {
    case .center: CGSize(width: 912, height: 346)
    case .bottom, .top: CGSize(width: 1140, height: 322)
    case .left, .right: CGSize(width: 362, height: 760)
    }
  }

  var minimumSize: CGSize {
    isVertical ? CGSize(width: 308, height: 342) : CGSize(width: 380, height: 270)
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
    var origin = CGPoint(x: bounds.midX - width / 2, y: bounds.midY - height / 2)
    switch self {
    case .center: break
    case .bottom: origin.y = bounds.minY
    case .top: origin.y = bounds.maxY - height
    case .left: origin.x = bounds.minX
    case .right: origin.x = bounds.maxX - width
    }
    return CGRect(origin: origin, size: CGSize(width: width, height: height))
  }

  /// Move the content inside the window's clip, never across to another display.
  func hiddenOffset(for size: CGSize) -> CGSize {
    switch self {
    case .center: .zero
    case .bottom: CGSize(width: 0, height: size.height)
    case .top: CGSize(width: 0, height: -size.height)
    case .left: CGSize(width: -size.width, height: 0)
    case .right: CGSize(width: size.width, height: 0)
    }
  }
}
