import Foundation

extension String {
  // Repeated attachment placeholders can hang CoreText during line truncation.
  // https://github.com/p0deje/Maccy/issues/1520
  var containsScalarsUnsafeForTitleLayout: Bool {
    unicodeScalars.contains("\u{FFFC}")
  }

  func removingScalarsUnsafeForTitleLayout() -> String {
    guard containsScalarsUnsafeForTitleLayout else { return self }
    // A combining mark can share the placeholder's grapheme. Keep the mark.
    var result = self
    result.unicodeScalars.removeAll { $0 == "\u{FFFC}" }
    return result
  }
}
