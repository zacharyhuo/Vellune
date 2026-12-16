import SwiftUI

/// SwiftUI's segmented picker doesn't expose individual segment widths.
/// AppKit draws the entire control, including selection, focus and dividers.
struct CategoryPicker: NSViewRepresentable {
  let labels: [String]
  let widths: [CGFloat]
  let selected: Int
  let select: (Int) -> Void

  private static let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)

  static func measure(_ label: String) -> CGFloat {
    ceil((label as NSString).size(withAttributes: [.font: font]).width)
  }

  func makeNSView(context: Context) -> Control {
    let picker = Control()
    picker.target = picker
    picker.action = #selector(Control.choose)
    picker.trackingMode = .selectOne
    picker.controlSize = .extraLarge
    picker.borderShape = .capsule
    picker.segmentDistribution = .fill
    picker.font = Self.font
    picker.setAccessibilityLabel(String(localized: "Category"))
    picker.setAccessibilityIdentifier("card-categories")
    return picker
  }

  func updateNSView(_ picker: Control, context: Context) {
    picker.select = select
    if picker.segmentCount != labels.count { picker.segmentCount = labels.count }
    for index in labels.indices {
      if picker.label(forSegment: index) != labels[index] {
        picker.setLabel(labels[index], forSegment: index)
        picker.setToolTip(labels[index], forSegment: index)
      }
    }
    picker.fit(widths)
    if picker.selectedSegment != selected { picker.selectedSegment = selected }
  }

  final class Control: NSSegmentedControl {
    var select: ((Int) -> Void)?
    private var fittedWidths: [CGFloat] = []

    func fit(_ widths: [CGFloat]) {
      guard !widths.isEmpty, fittedWidths != widths else { return }
      fittedWidths = widths
      for i in widths.indices { setWidth(widths[i], forSegment: i) }

      // The system adds its own insets and dividers outside the segment widths.
      // Measure that space so the last segment fits inside the scroll view.
      let extra = intrinsicContentSize.width - widths.reduce(0, +)
      guard extra > 0 else { return }
      let adjustment = extra / CGFloat(widths.count)
      for i in widths.indices { setWidth(max(1, widths[i] - adjustment), forSegment: i) }
    }

    @objc func choose() {
      guard selectedSegment >= 0 else { return }
      select?(selectedSegment)
    }
  }
}
