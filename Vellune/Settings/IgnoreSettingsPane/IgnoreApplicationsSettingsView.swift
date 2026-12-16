import Defaults
import SwiftUI

struct IgnoreApplicationsSettingsView: View {
  @Default(.ignoredApps) private var ignoredApps
  @Default(.ignoreAllAppsExceptListed) private var allowList

  var body: some View {
    VStack(alignment: .leading) {
      ApplicationList(applications: $ignoredApps, context: .ignore(allowList: allowList)) {
        Toggle(isOn: $allowList) {
          Text("IgnoredAllAppsExceptListed", tableName: "IgnoreSettings")
        }
      }
      Text("IgnoredAppsDescription", tableName: "IgnoreSettings")
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.secondary)
        .controlSize(.small)
    }.padding()
  }
}

#Preview {
  IgnoreApplicationsSettingsView()
    .environment(\.locale, .init(identifier: "en"))
}
