import Defaults
import SwiftUI

struct AppearanceSettingsPane: View {
  @Default(.hideFromCapture) private var hideFromCapture
  @Default(.unlockWithTouchID) private var requireUnlock
  @Default(.previewCards) private var previewCards
  @Default(.previewDelay) private var previewDelay
  @Default(.pinTo) private var pinTo
  @Default(.highlightMatch) private var highlightMatch
  @Default(.menuIcon) private var menuIcon
  @Default(.showInStatusBar) private var showInStatusBar

  var body: some View {
    Form {
      Section("Menu bar") {
        Toggle(isOn: $showInStatusBar) {
          Text("ShowMenuIcon", tableName: "AppearanceSettings")
        }
        .accessibilityIdentifier("show-menu-icon")
        Picker("Menu bar icon", selection: $menuIcon) {
          ForEach(MenuIcon.allCases) { icon in Image(nsImage: icon.image) }
        }
        .pickerStyle(.segmented)
        .disabled(!showInStatusBar)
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
        Toggle(isOn: $previewCards) {
          Text("OpenPreviewAutomatically", tableName: "AppearanceSettings")
        }
        IntegerSetting(label: Text("PreviewDelay", tableName: "AppearanceSettings"),
                       value: $previewDelay, range: 200...100_000, step: 100)
          .disabled(!previewCards)
          .help(Text("PreviewDelayTooltip", tableName: "AppearanceSettings"))
      }
    }
  }
}
