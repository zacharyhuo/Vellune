import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import VelluneCore

@Test(arguments: PanelPlacement.allCases)
func panelFitsDisplay(_ position: PanelPlacement) {
  for screen in [
    CGRect(x: -1920, y: -35, width: 1920, height: 1010),
    CGRect(x: 0, y: 52, width: 1280, height: 640),
    CGRect(x: 1120, y: -800, width: 300, height: 240)
  ] {
    for size in [CGSize.zero, position.defaultSize, CGSize(width: 10_000, height: 10_000)] {
      let frame = position.frame(in: screen, preferred: size)
      #expect(screen.contains(frame))
      #expect(frame.width >= min(position.minimumSize.width, screen.width))
      #expect(frame.height >= min(position.minimumSize.height, screen.height))
    }
  }
}

@Test func horizontalPresentationsStayCenteredOnTheSameDisplay() {
  let bounds = CGRect(x: -10, y: 47, width: 1512, height: 910)
  let size = CGSize(width: 420, height: 440)
  #expect(PanelPlacement.center.frame(in: bounds, preferred: size).midX == bounds.midX)
  #expect(PanelPlacement.center.frame(in: bounds, preferred: size).midY == bounds.midY)
  #expect(PanelPlacement.bottom.frame(in: bounds, preferred: size).minY == bounds.minY + 12)
  #expect(PanelPlacement.top.frame(in: bounds, preferred: size).maxY == bounds.maxY - 12)
  #expect(PanelPlacement.center.hiddenOffset(for: size) == .zero)
  #expect(PanelPlacement.bottom.hiddenOffset(for: size).height == 440)
  #expect(PanelPlacement.top.hiddenOffset(for: size).height == -440)
}

@Test func removedSidePreferencesFallBackToCenteredCards() {
  let frame = CGRect(x: 75, y: 220, width: 1440, height: 900)
  for raw in ["left", "right", "unknown"] {
    let placement = PanelPlacement(rawValue: raw) ?? .center
    let restored = placement.frame(in: frame, preferred: placement.defaultSize)
    #expect(restored.midX == frame.midX)
    #expect(restored.midY == frame.midY)
    #expect(restored.width > restored.height)
  }
  for placement in PanelPlacement.allCases {
    #expect(placement.frame(in: frame, preferred: placement.defaultSize).midX == frame.midX)
    #expect(placement.hiddenOffset(for: placement.defaultSize).width == 0)
  }
}

@Test func cardRowFadesOnlyAtEdgesWithHiddenContent() {
  func fade(at x: CGFloat) -> CardRowGeometry {
    let viewport = CGRect(x: x, y: 0, width: 500, height: 220)
    return CardRowGeometry(visible: viewport, contentWidth: 900, cardCount: 3)
  }

  #expect(fade(at: 0).leadingFade == 0)
  #expect(fade(at: 0).trailingFade == 24)
  #expect(fade(at: 8).leadingFade == 8)
  #expect(fade(at: 200).leadingFade == 24)
  #expect(fade(at: 200).trailingFade == 24)
  #expect(fade(at: 395).trailingFade == 5)
  #expect(fade(at: 400).leadingFade == 24)
  #expect(fade(at: 400).trailingFade == 0)
  #expect(fade(at: -15) == fade(at: 0))
  #expect(fade(at: 420) == fade(at: 400))
}

@Test func alignedCardsStaySharpInsideAScrolledRow() {
  // Eight 275-point cards with 12-point gaps. A keyboard jump places
  // card four against the right edge, with more cards still offscreen.
  func fade(at x: CGFloat) -> CardRowGeometry {
    let viewport = CGRect(x: x, y: 0, width: 884, height: 257)
    return CardRowGeometry(visible: viewport, contentWidth: 2284, cardCount: 8)
  }
  #expect(fade(at: 252).trailingFade == 0)
  #expect(fade(at: 252).leadingFade == 24)
  #expect(fade(at: 244).trailingFade == 8)
  #expect(fade(at: 287).leadingFade == 0)
  #expect(fade(at: 287).trailingFade == 24)
  #expect(fade(at: 293).leadingFade == 6)
}

@Test func cardRowFadesDisappearWhenAllCardsFit() {
  let viewport = CGRect(x: 12, y: 0, width: 500, height: 220)
  for (count, width) in [0, 220, 500].enumerated() {
    let fade = CardRowGeometry(visible: viewport, contentWidth: CGFloat(width), cardCount: count)
    #expect(fade.leadingFade == 0)
    #expect(fade.trailingFade == 0)
  }
  let almostFits = CardRowGeometry(visible: viewport, contentWidth: 516, cardCount: 2)
  #expect(almostFits.leadingFade == 12)
  #expect(almostFits.trailingFade == 4)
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
