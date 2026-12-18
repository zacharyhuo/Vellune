import Foundation
import Defaults

enum HighlightMatch: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
  case color
  case bold
  case italic
  case underline

  var id: Self { self }

  var description: String {
    switch self {
    case .bold:
      return AppLanguage.text("HighlightMatchBold", table: "AppearanceSettings")
    case .color:
      return AppLanguage.text("HighlightMatchColor", table: "AppearanceSettings")
    case .italic:
      return AppLanguage.text("HighlightMatchItalic", table: "AppearanceSettings")
    case .underline:
      return AppLanguage.text("HighlightMatchUnderline", table: "AppearanceSettings")
    }
  }
}
