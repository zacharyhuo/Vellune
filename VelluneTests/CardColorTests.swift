import Testing
@testable import Vellune

@MainActor
struct CardColorTests {
  @Test("Card swatch from hex", arguments: ["fff", "#ff8942"])
  func swatchFromHex(hex: String) {
    #expect(HistoryCard.color(hex) != nil)
  }

  @Test("Card swatch from non-hex string")
  func swatchFromNonHexString() {
    #expect(HistoryCard.color("foo") == nil)
  }
}
