import Defaults
import SwiftUI

struct AdvancedSettingsPane: View {
  @Default(.ignoreEvents) private var paused
  private let domain = Bundle.main.bundleIdentifier ?? "io.github.zacharyhuo.Vellune"
  private let copyComment = NSLocalizedString("CopyDataComment", tableName: "AdvancedSettings", comment: "")

  var body: some View {
    Form {
      Section {
        Toggle("Pause recording", isOn: Binding(
          get: { paused }, set: { Clipboard.shared.setPaused($0) }
        ))
      } footer: {
        Text("TurnOffViaMenuIconDescription", tableName: "AdvancedSettings")
      }
      Section {
        Defaults.Toggle(key: .clearOnQuit) {
          Text("ClearHistoryOnQuit", tableName: "AdvancedSettings")
        }
        .help(Text("ClearHistoryOnQuitTooltip", tableName: "AdvancedSettings"))
        .accessibilityIdentifier("clear-on-quit")
        Defaults.Toggle(key: .clearSystemClipboard) {
          Text("ClearSystemClipboard", tableName: "AdvancedSettings")
        }
        .help(Text("ClearSystemClipboardTooltip", tableName: "AdvancedSettings"))
      }
      Section {
        DisclosureGroup("Scripting") {
          Text("TurnOffDescription", tableName: "AdvancedSettings")
          Text(verbatim: """
            defaults write \(domain) ignoreEvents -bool true
            # \(copyComment)
            defaults write \(domain) ignoreEvents -bool false
            """)
            .font(.system(.callout, design: .monospaced))
          Text("Skip the next copy")
          Text(verbatim: "defaults write \(domain) ignoreOnlyNextEvent -bool true")
            .font(.system(.callout, design: .monospaced))
        }
        .textSelection(.enabled)
      }
    }
  }
}
