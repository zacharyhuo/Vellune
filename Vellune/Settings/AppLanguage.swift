import Defaults
import SwiftUI

nonisolated enum AppLanguage: String, Defaults.Serializable {
  case system
  case english = "en"
  case simplifiedChinese = "zh-Hans"

  var locale: Locale {
    self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue)
  }

  // AppKit, shortcut validation and notifications don't read SwiftUI's locale.
  private var bundle: Bundle {
    guard self != .system, let url = Bundle.main.url(forResource: rawValue, withExtension: "lproj"),
          let bundle = Bundle(url: url) else { return .main }
    return bundle
  }

  static var current: Self { Defaults[.appLanguage] }

  func localized(_ key: String, table: String? = nil) -> String {
    bundle.localizedString(forKey: key, value: nil, table: table)
  }

  static func text(_ key: String, table: String? = nil) -> String {
    current.localized(key, table: table)
  }
}

struct LanguagePicker: View {
  @Binding var selection: AppLanguage

  var body: some View {
    Picker("Language", selection: $selection) {
      Text("System Default").tag(AppLanguage.system)
      Divider()
      Text(verbatim: "English").tag(AppLanguage.english)
      Text(verbatim: "简体中文").tag(AppLanguage.simplifiedChinese)
    }
    .pickerStyle(.menu)
  }
}
