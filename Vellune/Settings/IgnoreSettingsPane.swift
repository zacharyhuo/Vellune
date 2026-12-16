import SwiftUI

struct IgnoreSettingsPane: View {
  private enum Mode { case applications, types, patterns }
  @State private var mode = Mode.applications

  var body: some View {
    VStack(spacing: 0) {
      Picker(selection: $mode) {
        Text("ApplicationsTab", tableName: "IgnoreSettings").tag(Mode.applications)
        Text("PasteboardTypesTab", tableName: "IgnoreSettings").tag(Mode.types)
        Text("RegexpTab", tableName: "IgnoreSettings").tag(Mode.patterns)
      } label: {
        Text("Title", tableName: "IgnoreSettings")
      }
      .labelsHidden()
      .pickerStyle(.segmented)
      .padding([.horizontal, .top])
      switch mode {
      case .applications: IgnoreApplicationsSettingsView()
      case .types: IgnorePasteboardTypesSettingsView()
      case .patterns: IgnoreRegexpsSettingsView()
      }
    }
  }
}
