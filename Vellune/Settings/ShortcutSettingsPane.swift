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
        Text("Enable Type Text in Panel settings to use its shortcut.")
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
  }

  private func recorder(_ command: PanelCommand) -> some View {
    LabeledContent {
      ShortcutRecorder(command: command, shortcut: Binding(
        get: { PanelShortcuts.shared.bindings[command] },
        set: { shortcut in
          command.name.shortcut = shortcut
          PanelShortcuts.shared.reload()
        }
      ), identifier: "shortcut-" + command.id)
    } label: {
      Text(LocalizedStringKey(command.titleKey))
    }
  }
}
