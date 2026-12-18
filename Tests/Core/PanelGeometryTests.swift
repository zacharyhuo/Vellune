import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import VelluneCore

@Test(arguments: PanelLayout.allCases)
func panelFitsDisplay(_ layout: PanelLayout) {
  for position in layout.positions {
    let placement = PanelPlacement(layout: layout, position: position)
    for screen in [
      CGRect(x: -1920, y: -35, width: 1920, height: 1010),
      CGRect(x: 0, y: 52, width: 1280, height: 640),
      CGRect(x: 1120, y: -800, width: 300, height: 240)
    ] {
      for size in [CGSize.zero, placement.defaultSize, CGSize(width: 10_000, height: 10_000)] {
        let frame = placement.frame(in: screen, preferred: size)
        #expect(screen.contains(frame))
        #expect(frame.width >= min(placement.minimumSize.width, screen.width))
        #expect(frame.height >= min(placement.minimumSize.height, screen.height))
      }
    }
  }
}

@Test func horizontalPresentationsStayCenteredOnTheSameDisplay() {
  let bounds = CGRect(x: -10, y: 47, width: 1512, height: 910)
  let size = CGSize(width: 420, height: 440)
  let center = PanelPlacement(layout: .horizontal, position: .center)
  let top = PanelPlacement(layout: .horizontal, position: .top)
  let bottom = PanelPlacement(layout: .horizontal, position: .bottom)
  #expect(center.defaultSize == CGSize(width: 912, height: 346))
  #expect(top.defaultSize == CGSize(width: 1140, height: 322))
  #expect(top.defaultSize == bottom.defaultSize)
  for placement in [center, top, bottom] {
    #expect(placement.frame(in: bounds, preferred: size).midX == bounds.midX)
    #expect(placement.minimumSize == CGSize(width: 380, height: 270))
  }
  #expect(center.frame(in: bounds, preferred: size).midY == bounds.midY)
  #expect(bottom.frame(in: bounds, preferred: size).minY == bounds.minY + 12)
  #expect(top.frame(in: bounds, preferred: size).maxY == bounds.maxY - 12)
  #expect(center.hiddenOffset(for: size) == .zero)
  #expect(bottom.hiddenOffset(for: size) == CGSize(width: 0, height: size.height))
  #expect(top.hiddenOffset(for: size) == CGSize(width: 0, height: -size.height))
}

@Test func verticalPanelsSlideFromPhysicalEdgesOrFadeInPlace() {
  let bounds = CGRect(x: -1600, y: -120, width: 1440, height: 860)
  let size = CGSize(width: 394, height: 628)
  let center = PanelPlacement(layout: .vertical, position: .center)
  let left = PanelPlacement(layout: .vertical, position: .left)
  let right = PanelPlacement(layout: .vertical, position: .right)
  for placement in [center, left, right] {
    #expect(placement.defaultSize.width < placement.defaultSize.height)
    #expect(placement.frame(in: bounds, preferred: size).midY == bounds.midY)
  }
  #expect(center.frame(in: bounds, preferred: size).midX == bounds.midX)
  #expect(left.frame(in: bounds, preferred: size).minX == bounds.minX + 12)
  #expect(right.frame(in: bounds, preferred: size).maxX == bounds.maxX - 12)
  #expect(center.hiddenOffset(for: size) == .zero)
  #expect(left.hiddenOffset(for: size) == CGSize(width: -size.width, height: 0))
  #expect(right.hiddenOffset(for: size) == CGSize(width: size.width, height: 0))
}

@Test func onlyValidPositionsAreRestoredForEachLayout() {
  #expect(PanelLayout.horizontal.positions == [.center, .top, .bottom])
  #expect(PanelLayout.vertical.positions == [.center, .left, .right])
  for layout in PanelLayout.allCases {
    for position in PanelPosition.allCases {
      let placement = PanelPlacement(layout: layout, position: position)
      let expected: PanelPosition = layout.positions.contains(position) ? position : .center
      #expect(placement.position == expected)
    }
  }
  // Legacy side preferences must not opt existing users into the new layout.
  for raw in ["left", "right", "unknown"] {
    let position = PanelPosition(rawValue: raw) ?? .center
    let placement = PanelPlacement(layout: .horizontal, position: position)
    #expect(placement.position == .center)
    #expect(placement.defaultSize.width > placement.defaultSize.height)
  }
}

@Test func searchSpaceCanChangeWithoutDisplacingCenteredTabs() {
  let labels: [CGFloat] = [16, 25, 30, 44, 25, 39]
  let resting = TabStripGeometry(labels: labels, viewport: 694, center: 392)
  let changed = TabStripGeometry(labels: labels, viewport: 514, center: 212)
  #expect(resting.widths == changed.widths)
  #expect(resting.width == 350)
  #expect(resting.leading + 64 == changed.leading + 244)
  #expect(resting.leading + resting.width / 2 == 392)
  #expect(changed.leading + changed.width / 2 == 212)
}

@Test func tabInsetsCompressBeforeAnyHorizontalOverflow() {
  // Four unequal titles need 151 points, plus three 3-point gaps.
  let labels: [CGFloat] = [30, 55, 40, 26]
  let snug = TabStripGeometry(labels: labels, viewport: 240, center: 120)
  #expect(snug.widths == [52.25, 77.25, 62.25, 48.25])
  #expect(snug.leading == 0)
  #expect(snug.width == 240)
  let minimum = TabStripGeometry(labels: labels, viewport: 216, center: 108)
  #expect(minimum.width == 216)
  #expect(minimum.widths == [46.25, 71.25, 56.25, 42.25])
  let offset = TabStripGeometry(labels: labels, viewport: 228, center: 65)
  #expect(offset.widths == minimum.widths)
  #expect(offset.leading == 0)
  #expect(offset.offset(for: 3, in: 228) == 0)
  let overflow = TabStripGeometry(labels: labels, viewport: 215, center: 107)
  #expect(overflow.widths == minimum.widths)
  #expect(overflow.leading == 0)
  #expect(overflow.offset(for: 3, in: 215) == 1)
  let more = TabStripGeometry(labels: labels + [168], viewport: 240, center: 120)
  #expect(abs(more.width - 401) < 0.001)
}

@Test func emptyAndSingleTabStayWithinTheirViewport() {
  let empty = TabStripGeometry(labels: [], viewport: 170, center: 90)
  #expect(empty.width == 0)
  #expect(empty.widths.isEmpty)
  let only = TabStripGeometry(labels: [20], viewport: 76, center: -10)
  #expect(only.leading == 0)
  #expect(only.width == 42)
  let long = TabStripGeometry(labels: [437], viewport: 90, center: 45)
  #expect(long.width == 451)
  #expect(long.leading == 0)
}

@Test func segmentsKeepTheirIndividualWidthsAndScrollOnlyInsideTheAvailableSpace() {
  let strip = TabStripGeometry(labels: [30, 90, 34], viewport: 100, center: 50)
  #expect(strip.widths.reduce(0, +) == strip.width)
  #expect(strip.widths[1] - strip.widths[0] == 60)
  #expect(strip.offset(for: 0, in: 100) == 0)
  #expect(strip.offset(for: 1, in: 100) > 0)
  #expect(strip.offset(for: 2, in: 100) == strip.width - 100)
  let ample = TabStripGeometry(labels: [30, 90, 34], viewport: 500, center: 200)
  #expect(ample.offset(for: 2, in: 500) == 0)
}

@Test func shortLabelsRespectTheSystemTabMinimumBeforeScrolling() {
  let labels: [CGFloat] = [16, 25, 31, 43, 27, 43]
  let narrow = TabStripGeometry(labels: labels, viewport: 344, center: 217)
  #expect(narrow.widths[0] == 42)
  #expect(narrow.widths[1] == 42)
  #expect(narrow.leading + narrow.widths.reduce(0, +) == 344)
  #expect(narrow.offset(for: 5, in: 344) == 0)

  let centered = TabStripGeometry(labels: labels, viewport: 330, center: 165)
  #expect(centered.widths.allSatisfy { $0 >= 42 })
  #expect(abs(centered.widths.reduce(0, +) - 330) < 0.001)
  #expect(centered.leading < 0.001)

  let short = Array(repeating: CGFloat(8), count: 12)
  let fit = TabStripGeometry(labels: short, viewport: 504, center: 252)
  #expect(fit.widths == Array(repeating: 42, count: 12))
  #expect(fit.offset(for: 11, in: 504) == 0)
  let overflow = TabStripGeometry(labels: short, viewport: 503, center: 251)
  #expect(overflow.offset(for: 11, in: 503) == 1)
}

@Test func verticalPreviewUsesThePreferredSideUnlessTheScreenEnds() {
  let screen = CGRect(x: -1710, y: 35, width: 1710, height: 980)
  let panel = CGRect(x: -1080, y: 140, width: 460, height: 660)
  let vertical = PanelPlacement(layout: .vertical, position: .center)
  let left = vertical.previewFrame(beside: panel, in: screen, preferLeft: true)
  let right = vertical.previewFrame(beside: panel, in: screen, preferLeft: false)
  #expect(left.maxX < panel.minX)
  #expect(right.minX > panel.maxX)
  #expect(screen.contains(left))
  #expect(screen.contains(right))
  let docked = panel.offsetBy(dx: -620, dy: 0)
  let flipped = vertical.previewFrame(beside: docked, in: screen, preferLeft: true)
  #expect(flipped.minX > docked.maxX)
  #expect(screen.contains(flipped))
}

@Test func horizontalPreviewStaysOutsideThePanelWheneverPossible() {
  let wide = CGRect(x: 0, y: 40, width: 2048, height: 1100)
  let narrow = CGRect(x: 400, y: -900, width: 1280, height: 850)
  let compact = CGRect(x: 0, y: 32, width: 1280, height: 640)
  for position in PanelLayout.horizontal.positions {
    let layout = PanelPlacement(layout: .horizontal, position: position)
    for screen in [wide, narrow, compact] {
      let panel = layout.frame(in: screen, preferred: layout.defaultSize)
      let frame = layout.previewFrame(beside: panel, in: screen, preferLeft: true)
      #expect(screen.contains(frame))
      #expect(!panel.intersects(frame))
      if screen == wide { #expect(frame.minX > panel.maxX) }
    }
  }
}

@Test func previewFitsAroundBothDefaultPanelsOnACompactDisplay() {
  let screen = CGRect(x: 0, y: 31, width: 1024, height: 674)
  for layout in PanelLayout.allCases {
    let placement = PanelPlacement(layout: layout, position: .center)
    let panel = placement.frame(in: screen, preferred: placement.defaultSize)
    let frame = placement.previewFrame(beside: panel, in: screen, preferLeft: true)
    #expect(screen.contains(frame))
    #expect(!frame.intersects(panel))
    if layout == .vertical { #expect(frame.maxX < panel.minX) }
  }
}

@Test func horizontalPreviewFlipsToTheLeftAtTheRightEdge() {
  let screen = CGRect(x: -1440, y: 0, width: 1440, height: 900)
  let panel = CGRect(x: -950, y: 120, width: 912, height: 346)
  let frame = PanelPlacement(layout: .horizontal, position: .center)
    .previewFrame(beside: panel, in: screen, preferLeft: false)
  #expect(screen.contains(frame))
  #expect(frame.maxX < panel.minX)
}

@Test func previewIsBoundedEvenWhenHistoryFillsTheDisplay() {
  let screen = CGRect(x: -490, y: -800, width: 490, height: 320)
  for layout in PanelLayout.allCases {
    let frame = PanelPlacement(layout: layout, position: .center)
      .previewFrame(beside: screen, in: screen, preferLeft: false)
    #expect(screen.contains(frame))
    #expect(frame.width >= 280)
    #expect(frame.height >= 200)
  }
}
