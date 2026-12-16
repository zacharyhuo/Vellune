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
