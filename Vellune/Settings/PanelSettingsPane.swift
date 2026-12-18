import AppKit
import Defaults
import SwiftUI

extension PanelPosition {
  var title: LocalizedStringKey {
    switch self {
    case .center: "Center"
    case .bottom: "Bottom"
    case .top: "Top"
    case .left: "Left"
    case .right: "Right"
    }
  }
}

struct PanelLayoutPicker: View {
  @Binding var layout: PanelLayout

  var body: some View {
    Picker("Layout", selection: $layout) {
      Text("Horizontal").tag(PanelLayout.horizontal)
      Text("Vertical").tag(PanelLayout.vertical)
    }
    .pickerStyle(.segmented)
  }
}

struct PanelPositionPicker: View {
  let layout: PanelLayout
  @Binding var position: PanelPosition

  var body: some View {
    Picker("Position", selection: Binding(
      get: { PanelPlacement(layout: layout, position: position).position },
      set: { position = $0 }
    )) {
      ForEach(layout.positions, id: \.self) { option in
        Text(option.title).tag(option)
      }
    }
    .pickerStyle(.segmented)
  }
}

struct PanelSettingsPane: View {
  @Default(.panelLayout) private var layout
  @Default(.placement) private var horizontalPosition
  @Default(.verticalPlacement) private var verticalPosition
  @Default(.popupScreen) private var screen
  @Default(.typingEnabled) private var typingEnabled
  @Default(.batchEnabled) private var batch
  @Default(.batchSeparator) private var separator
  @State private var screens = NSScreen.screens
  @State private var managingTabs = false
  @Environment(\.accessibilityReduceTransparency) private var reduced

  private var position: Binding<PanelPosition> {
    layout == .horizontal ? $horizontalPosition : $verticalPosition
  }

  var body: some View {
    Form {
      Section {
        PanelLayoutPicker(layout: $layout)
          .accessibilityIdentifier("panel-layout")
        PanelPositionPicker(layout: layout, position: position)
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
          Button("Reset size") {
            let placement = PanelPlacement.current
            Defaults[placement.sizePreference] = placement.defaultSize
          }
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
        Toggle("Enable Type Text", isOn: Binding(
          get: { typingEnabled },
          set: { enabled in
            typingEnabled = enabled
            if enabled { Accessibility.request() }
          }
        ))
        .accessibilityIdentifier("enable-type-text")
        AccessibilityRow()
          .accessibilityIdentifier("typing-accessibility")
      } footer: {
        Text("Type Text help")
      }
    }
    .sheet(isPresented: $managingTabs) { TabSettingsView() }
    .onChange(of: PanelPlacement(layout: layout, position: position.wrappedValue)) {
      AppState.shared.popup.close(immediate: true)
    }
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
