import Defaults
import SwiftUI

struct AppearanceSettingsPane: View {
  @Default(.hideFromCapture) private var hideFromCapture
  @Default(.unlockWithTouchID) private var requireUnlock
  @Default(.previewCards) private var previewCards
  @Default(.previewOnLeft) private var previewOnLeft
  @Default(.pinTo) private var pinTo
  @Default(.highlightMatch) private var highlightMatch
  @Default(.showInStatusBar) private var showInStatusBar

  var body: some View {
    Form {
      Section { AccentPicker() }

      Section("Menu bar") {
        Toggle(isOn: $showInStatusBar) {
          Text("ShowMenuIcon", tableName: "AppearanceSettings")
        }
        .accessibilityIdentifier("show-menu-icon")
        Defaults.Toggle(key: .showRecentCopyInMenuBar) {
          Text("ShowRecentCopyInMenuBar", tableName: "AppearanceSettings")
        }
        .disabled(!showInStatusBar || requireUnlock || hideFromCapture || Storage.shared.isProtected)
      }

      Section("Cards") {
        Picker(selection: $pinTo) {
          ForEach(PinsPosition.allCases) { position in Text(position.description) }
        } label: {
          Text("PinTo", tableName: "AppearanceSettings")
        }
        Picker(selection: $highlightMatch) {
          ForEach(HighlightMatch.allCases) { match in Text(match.description) }
        } label: {
          Text("HighlightMatches", tableName: "AppearanceSettings")
        }
        Defaults.Toggle(key: .showApplicationIcons) {
          Text("ShowApplicationIcons", tableName: "AppearanceSettings")
        }
        Defaults.Toggle(key: .showSpecialSymbols) {
          Text("ShowSpecialSymbols", tableName: "AppearanceSettings")
        }
        .help(Text("ShowSpecialSymbolsTooltip", tableName: "AppearanceSettings"))
        Defaults.Toggle(key: .showHexColorSwatch) {
          Text("ShowHexColorSwatch", tableName: "AppearanceSettings")
        }
        .help(Text("ShowHexColorSwatchTooltip", tableName: "AppearanceSettings"))
        Defaults.Toggle(key: .showFooter) {
          Text("ShowFooter", tableName: "AppearanceSettings")
        }
      }

      Section {
        Toggle("Show details on hover", isOn: $previewCards)
        Picker("Vertical preview side", selection: $previewOnLeft) {
          Text("Left").tag(true)
          Text("Right").tag(false)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("preview-side")
      } footer: {
        Text("Hover over a card for half a second to see details. If space is limited, the preview moves to a side that fits.")
      }
    }
  }
}
