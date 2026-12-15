import SwiftUI
import Defaults

struct AdvancedSettingsPane: View {
  @Default(.ignoreEvents) private var paused
  private let domain = Bundle.main.bundleIdentifier ?? "io.github.zacharyhuo.Vellune"
  private let copyComment = NSLocalizedString("CopyDataComment", tableName: "AdvancedSettings", comment: "")

  var body: some View {
    VStack(alignment: .leading) {
      Toggle(isOn: Binding(get: { paused }, set: { Clipboard.shared.setPaused($0) })) {
        Text("TurnOff", tableName: "AdvancedSettings")
      }
      Text("TurnOffDescription", tableName: "AdvancedSettings")
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.gray)
        .controlSize(.small)
      // Commands are literal shell syntax. Only the comment can be translated.
      Text(verbatim: """
        defaults write \(domain) ignoreEvents -bool true
        # \(copyComment)
        defaults write \(domain) ignoreEvents -bool false
        """)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.gray)
        .font(.system(size: 11, design: .monospaced))
        .controlSize(.small)
        .padding(.vertical, 2)
      Text("TurnOffViaMenuIconDescription", tableName: "AdvancedSettings")
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.gray)
        .controlSize(.small)
      Text(verbatim: "defaults write \(domain) ignoreOnlyNextEvent -bool true")
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.gray)
        .font(.system(size: 11, design: .monospaced))
        .controlSize(.small)
        .padding(.vertical, 2)

      Divider()

      Defaults.Toggle(key: .clearOnQuit) {
        Text("ClearHistoryOnQuit", tableName: "AdvancedSettings")
      }.help(Text("ClearHistoryOnQuitTooltip", tableName: "AdvancedSettings"))

      Defaults.Toggle(key: .clearSystemClipboard) {
        Text("ClearSystemClipboard", tableName: "AdvancedSettings")
      }.help(Text("ClearSystemClipboardTooltip", tableName: "AdvancedSettings"))
    }
    .frame(minWidth: 350, maxWidth: 450)
    .padding()
  }
}

#Preview {
  AdvancedSettingsPane()
    .environment(\.locale, .init(identifier: "en"))
}
