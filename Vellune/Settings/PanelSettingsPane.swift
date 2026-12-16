import AppKit
import Defaults
import SwiftUI

extension PanelPlacement {
  var title: LocalizedStringKey {
    switch self {
    case .center: "Center"
    case .bottom: "Bottom"
    case .top: "Top"
    }
  }
}

struct PanelSettingsPane: View {
  @Default(.placement) private var placement
  @Default(.popupScreen) private var screen
  @Default(.batchEnabled) private var batch
  @Default(.batchSeparator) private var separator
  @State private var screens = NSScreen.screens
  @State private var managingTabs = false
  @Environment(\.accessibilityReduceTransparency) private var reduced

  var body: some View {
    Form {
      Section {
        Picker("Position", selection: $placement) {
          ForEach(PanelPlacement.allCases, id: \.self) { position in
            Text(position.title).tag(position)
          }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("panel-position")
        if screens.count > 1 {
          Picker("Display", selection: $screen) {
            Text("Active display").tag(0)
            ForEach(Array(screens.enumerated()), id: \.offset) { index, display in
              Text(verbatim: display.localizedName).tag(index + 1)
            }
          }
        }
        LabeledContent("Tabs") {
          Button("Manage tabs…") { managingTabs = true }
            .accessibilityIdentifier("manage-tabs")
        }
        LabeledContent("Panel size") {
          Button("Reset size") { Defaults[placement.sizePreference] = placement.defaultSize }
        }
        Defaults.Toggle(key: .glassEnabled) { Text("Liquid Glass on panel and cards") }
      } footer: {
        if reduced {
          Text("Reduce Transparency is on. Solid backgrounds take precedence.")
        } else {
          Text("Drag the panel edges to resize.")
        }
      }

      Section {
        Defaults.Toggle(key: .batchEnabled) { Text("Select and paste multiple items") }
        Picker("Join text with", selection: $separator) {
          Text("New line").tag(BatchSeparator.newline)
          Text("Space").tag(BatchSeparator.space)
          Text("Tab").tag(BatchSeparator.tab)
          Text("Nothing").tag(BatchSeparator.none)
        }
        .disabled(!batch)
      } header: {
        Text("Batch paste")
      } footer: {
        Text("Use ⌘-click or ⇧ and the arrow keys. Text follows the selection order. Other formats depend on the receiving app.")
      }

      Section {
        Defaults.Toggle(key: .typingEnabled) { Text("Enable Type Text") }
      } footer: {
        Text("Sends text as keystrokes without changing the clipboard. Requires Accessibility permission. Switching apps or pressing a modifier stops typing.")
      }
    }
    .sheet(isPresented: $managingTabs) { TabSettingsView() }
    .onChange(of: placement) { AppState.shared.popup.close(immediate: true) }
    .onChange(of: batch) {
      let navigator = AppState.shared.navigator
      navigator.isManualMultiSelect = false
      navigator.select(item: navigator.leadHistoryItem)
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
      screens = NSScreen.screens
      if screen > screens.count { screen = 0 }
    }
  }
}
