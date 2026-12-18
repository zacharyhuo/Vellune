import Foundation
import Defaults

enum PinsPosition: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
  case top
  case bottom

  var id: Self { self }

  var description: String {
    switch self {
    case .top:
      return AppLanguage.text("PinToTop", table: "AppearanceSettings")
    case .bottom:
      return AppLanguage.text("PinToBottom", table: "AppearanceSettings")
    }
  }
}
