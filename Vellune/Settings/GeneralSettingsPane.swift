import Defaults
import LaunchAtLogin
import SwiftUI

struct GeneralSettingsPane: View {
  @Default(.appLanguage) private var language
  @Default(.notificationsEnabled) private var notificationsEnabled
  @Default(.searchMode) private var searchMode
  @Default(.pasteByDefault) private var paste
  @Default(.removeFormattingByDefault) private var plainText
  @State private var updater = SoftwareUpdater.shared

  private let notificationsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.notifications?id=\(Bundle.main.bundleIdentifier ?? "")"
  )

  var body: some View {
    Form {
      Section {
        LanguagePicker(selection: $language)
          .accessibilityIdentifier("settings-language")
        LaunchAtLogin.Toggle {
          Text("LaunchAtLogin", tableName: "GeneralSettings")
        }
        .accessibilityIdentifier("launch-at-login")
        Picker(selection: $searchMode) {
          ForEach(Search.Mode.allCases) { mode in Text(mode.description) }
        } label: {
          Text("Search", tableName: "GeneralSettings")
        }
      }

      Section {
        Toggle(isOn: $paste) { Text("PasteAutomatically", tableName: "GeneralSettings") }
          .onChange(of: paste) { if paste { Accessibility.request() } }
        Toggle(isOn: $plainText) { Text("PasteWithoutFormatting", tableName: "GeneralSettings") }
      } footer: {
        Text(verbatim: String(
          format: AppLanguage.text("Modifiers", table: "GeneralSettings"),
          HistoryItemAction.copy.modifierFlags.description,
          HistoryItemAction.paste.modifierFlags.description,
          HistoryItemAction.pasteWithoutFormatting.modifierFlags.description
        ))
        .fixedSize(horizontal: false, vertical: true)
      }

      Section {
        Toggle("Notify me when the clipboard changes", isOn: $notificationsEnabled)
          .onChange(of: notificationsEnabled) {
            if notificationsEnabled { Notifier.authorize() } else { Notifier.redact() }
          }
        if let notificationsURL {
          Link(destination: notificationsURL) {
            Text("NotificationsAndSounds", tableName: "GeneralSettings")
          }
        }
      }

      Section {
        Toggle(isOn: $updater.automaticallyChecksForUpdates) {
          Text("CheckForUpdates", tableName: "GeneralSettings")
        }
        Button {
          updater.checkForUpdates()
        } label: {
          Text("CheckNow", tableName: "GeneralSettings")
        }
        .disabled(updater.checking)
      }

      Section {
        Button("Quit Vellune") { AppState.shared.quit() }
          .accessibilityIdentifier("settings-quit")
      }
    }
  }
}
