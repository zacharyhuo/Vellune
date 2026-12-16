import KeyboardShortcuts
import SwiftUI

struct ShortcutSettingsPane: View {
  @State private var resetting = false

  var body: some View {
    Form {
      Section {
        recorder(.popup)
      } header: {
        Text("Global shortcut")
      } footer: {
        Text("Hold the modifiers and repeat the shortcut to cycle through history.")
      }

      Section {
        ForEach(PanelCommand.allCases.dropFirst()) { command in
          recorder(command)
        }
      } header: {
        Text("When the panel is open")
      } footer: {
        Text("Tab shortcuts apply to cards. Type Text must be enabled in Panel settings.")
      }

      Section {
        Button("Restore default shortcuts…") { resetting = true }
          .confirmationDialog("Restore all default shortcuts?", isPresented: $resetting) {
            Button("Restore defaults", role: .destructive) {
              KeyboardShortcuts.reset(PanelCommand.allCases.map(\.name))
              PanelShortcuts.shared.reload()
            }
            Button("Cancel", role: .cancel) {}
          }
      }
    }
    .formStyle(.grouped)
    .frame(width: 600, height: 510)
  }

  private func recorder(_ command: PanelCommand) -> some View {
    LabeledContent {
      KeyboardShortcuts.Recorder(for: command.name) { _ in
        PanelShortcuts.shared.reload()
      }
      .shortcutValidation { PanelShortcuts.shared.validate($0, for: command) }
      .accessibilityLabel(Text(verbatim: command.title))
      .accessibilityIdentifier("shortcut-" + command.id)
    } label: {
      Text(verbatim: command.title)
    }
  }
}
