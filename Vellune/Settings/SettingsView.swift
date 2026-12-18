import SwiftUI

/// One native window hosts every preference. Switching the detail should
/// never resize the window or disturb the sidebar selection.
struct SettingsView: View {
  @State private var selection: Page? = .general

  var body: some View {
    NavigationSplitView {
      List(Page.allCases, selection: $selection) { page in
        Label {
          Text(verbatim: page.title)
        } icon: {
          Image(systemName: page.symbol)
            .font(.body.weight(.medium))
            .foregroundStyle(.white)
            .frame(width: 23, height: 23)
            .background(page.tint.gradient, in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(.vertical, 3)
        .tag(page)
        .accessibilityIdentifier("settings-" + page.rawValue)
      }
      .listStyle(.sidebar)
      .navigationSplitViewColumnWidth(min: 164, ideal: 190, max: 260)
      .toolbar(removing: .sidebarToggle)
    } detail: {
      let page = selection ?? .general
      page.detail
        .formStyle(.grouped)
        .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(page.title)
    }
    .navigationSplitViewStyle(.balanced)
    .modifier(AppAppearance())
    .frame(minWidth: 680, idealWidth: 816, minHeight: 468, idealHeight: 586)
  }

  static func makeWindow() -> NSWindow {
    let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
    window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
    window.toolbarStyle = .unified
    window.isReleasedWhenClosed = false
    window.isRestorable = false
    window.setAccessibilityIdentifier("vellune-settings")
    window.setContentSize(NSSize(width: 816, height: 586))
    window.center()
    if !AppDelegate.isTesting { window.setFrameAutosaveName("VelluneSettings") }
    return window
  }

  private enum Page: String, CaseIterable, Identifiable {
    case general, panel, appearance, shortcuts, storage, ignore, privacy, advanced

    var id: Self { self }

    var title: String {
      switch self {
      case .general: AppLanguage.text("Title", table: "GeneralSettings")
      case .panel: AppLanguage.text("Panel")
      case .appearance: AppLanguage.text("Title", table: "AppearanceSettings")
      case .shortcuts: AppLanguage.text("Shortcuts")
      case .storage: AppLanguage.text("Title", table: "StorageSettings")
      case .ignore: AppLanguage.text("Title", table: "IgnoreSettings")
      case .privacy: AppLanguage.text("Privacy")
      case .advanced: AppLanguage.text("Title", table: "AdvancedSettings")
      }
    }

    var symbol: String {
      switch self {
      case .general: "gearshape"
      case .panel: "rectangle.stack"
      case .appearance: "paintpalette"
      case .shortcuts: "keyboard"
      case .storage: "externaldrive"
      case .ignore: "nosign"
      case .privacy: "lock.shield"
      case .advanced: "slider.horizontal.3"
      }
    }

    var tint: Color {
      switch self {
      case .general, .advanced: .gray
      case .panel: .teal
      case .appearance: .purple
      case .shortcuts: .blue
      case .storage: .indigo
      case .ignore: .red
      case .privacy: .green
      }
    }

    @ViewBuilder var detail: some View {
      switch self {
      case .general: GeneralSettingsPane()
      case .panel: PanelSettingsPane()
      case .appearance: AppearanceSettingsPane()
      case .shortcuts: ShortcutSettingsPane()
      case .storage: StorageSettingsPane()
      case .ignore: IgnoreSettingsPane()
      case .privacy: PrivacySettingsPane()
      case .advanced: AdvancedSettingsPane()
      }
    }
  }
}

/// Commit only a complete, valid value. A partially typed history limit
/// must never trigger pruning.
struct IntegerSetting: View {
  let label: Text
  @Binding var value: Int
  let range: ClosedRange<Int>
  var step = 1

  private var formatter: NumberFormatter {
    let formatter = NumberFormatter()
    formatter.allowsFloats = false
    formatter.minimum = range.lowerBound as NSNumber
    formatter.maximum = range.upperBound as NSNumber
    return formatter
  }

  var body: some View {
    LabeledContent {
      HStack {
        TextField("", value: $value, formatter: formatter)
          .frame(width: 72)
          .multilineTextAlignment(.trailing)
        Stepper("", value: $value, in: range, step: step)
      }
      .labelsHidden()
      .accessibilityLabel(label)
    } label: {
      label
    }
  }
}
