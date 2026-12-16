import SwiftUI

/// SwiftUI's tabs picker uses uniform widths. Let AppKit draw and track
/// the same native tabs with a width tailored to each label.
struct CategoryPicker: NSViewRepresentable {
  let labels: [String]
  let widths: [CGFloat]
  let selected: Int
  let select: (Int) -> Void

  // The extra-large capsule keeps a minimum hit target even for short titles.
  static let minimumTabWidth: CGFloat = 42
  private static let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)

  static func measure(_ label: String) -> CGFloat {
    ceil((label as NSString).size(withAttributes: [.font: font]).width)
  }

  func makeNSView(context: Context) -> Control {
    let picker = Control()
    picker.target = picker
    picker.action = #selector(Control.choose)
    picker.trackingMode = .selectOne
    picker.role = .tabs
    picker.controlSize = .extraLarge
    picker.borderShape = .capsule
    picker.segmentDistribution = .fill
    picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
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
    if picker.selectedSegment != selected { picker.selectedSegment = selected }
    picker.fit(widths)
  }

  final class Control: NSSegmentedControl {
    var select: ((Int) -> Void)?
    private var fittedWidths: [CGFloat] = []
    private var tabInset: CGFloat = 0

    func fit(_ widths: [CGFloat]) {
      guard !widths.isEmpty, fittedWidths != widths else { return }
      // AppKit adds insets outside the specified widths. Measure once per
      // configuration, before the control has been fitted to the viewport.
      if widths.count != fittedWidths.count {
        for i in widths.indices { setWidth(widths[i], forSegment: i) }
        let extra = intrinsicContentSize.width - widths.reduce(0, +)
        tabInset = max(0, extra / CGFloat(widths.count))
      }
      for i in widths.indices { setWidth(max(1, widths[i] - tabInset), forSegment: i) }
      fittedWidths = widths
    }

    @objc func choose() {
      guard selectedSegment >= 0 else { return }
      select?(selectedSegment)
    }
  }
}
