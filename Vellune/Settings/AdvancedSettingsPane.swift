import Defaults
import SwiftUI

struct AdvancedSettingsPane: View {
  @Default(.recordingMode) private var recordingMode

  var body: some View {
    Form {
      Section {
        Toggle("Pause recording", isOn: Binding(
          get: { recordingMode.isPaused }, set: { Clipboard.shared.setPaused($0) }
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
    }
  }
}
