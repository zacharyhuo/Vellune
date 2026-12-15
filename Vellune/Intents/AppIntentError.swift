import Foundation

enum AppIntentError: Swift.Error, CustomLocalizedStringResourceConvertible {
  case notFound, unavailable

  var localizedStringResource: LocalizedStringResource {
    switch self {
    case .unavailable: return "Unlock Vellune to access clipboard history."
    case .notFound: return "Clipboard item not found"
    }
  }
}
