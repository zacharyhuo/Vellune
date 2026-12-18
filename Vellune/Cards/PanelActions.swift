import Defaults
import SwiftUI

func panelCommandHelp(_ label: LocalizedStringKey, command: PanelCommand) -> Text {
  guard let shortcut = PanelShortcuts.shared.bindings[command] else { return Text(label) }
  return Text("\(Text(label))  \(shortcut.description)")
}

struct PanelActions: View {
  @Environment(AppState.self) private var state
  @Environment(ModifierFlags.self) private var modifiers
  @Default(.suppressClearAlert) private var suppressClearAlert
  @Default(.recordingMode) private var recordingMode

  var body: some View {
    let all = modifiers.flags.contains(.shift)
    return HStack(spacing: 6) {
      Button {
        state.requestClear(all ? .all : .unpinned)
      } label: {
        Image(systemName: all ? "trash.fill" : "trash")
          .frame(width: 26, height: 26)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(all ? "clear_all" : "clear"))
      .accessibilityIdentifier(all ? "card-clear-all" : "card-clear")
      .help(panelCommandHelp(all ? "clear_all_tooltip" : "clear_tooltip", command: all ? .clearHistoryAll : .clearHistory))
      .confirmationDialog(
        state.pendingClear == .all ? "Clear history including pins" : "Clear unpinned history",
        isPresented: Binding(
          get: { state.pendingClear != nil },
          set: { if !$0 { state.pendingClear = nil } }
        ),
        titleVisibility: .visible, presenting: state.pendingClear
      ) { scope in
        Button("clear_alert_confirm", role: .destructive) { state.clear(scope) }
          .accessibilityIdentifier("confirmation-confirm")
        Button("clear_alert_cancel", role: .cancel) {}
      } message: { _ in
        Text("clear_alert_comment")
      }
      .dialogSuppressionToggle(isSuppressed: $suppressClearAlert)
      action("preferences", symbol: "gearshape", command: .settings) {
        state.openPreferences()
      }
      .contextMenu { Button("about") { state.openAbout() } }
      action(recordingMode.isPaused ? "Resume recording" : "Pause recording",
             symbol: recordingMode.isPaused ? "play.fill" : "pause.fill", command: .pauseRecording) {
        Clipboard.shared.setPaused(!recordingMode.isPaused)
      }
      .foregroundStyle(recordingMode.isPaused ? Color.orange : Color.primary)
      action("quit", symbol: "power", command: .quit) { state.quit() }
    }
    .font(.system(size: 14, weight: .medium))
    .excludeFromWindowMovableByBackground()
  }

  private func action(_ label: LocalizedStringKey, symbol: String, command: PanelCommand,
                      perform: @escaping () -> Void) -> some View {
    Button(action: perform) {
      Image(systemName: symbol).frame(width: 26, height: 26).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("card-" + (command == .pauseRecording ? "pause" : command.id))
    .help(panelCommandHelp(label, command: command))
  }
}
