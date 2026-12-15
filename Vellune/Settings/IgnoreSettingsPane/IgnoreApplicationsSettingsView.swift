import SwiftUI
import Defaults

struct IgnoreApplicationsSettingsView: View {
  @Default(.ignoredApps) private var ignoredApps

  @State private var isAdding = false
  @State private var selection = ""
  @State private var running: [NSRunningApplication] = []

  private func refreshRunningApps() {
    var seen = Set<String>()
    running = NSWorkspace.shared.runningApplications.filter {
      guard $0.activationPolicy == .regular, let identifier = $0.bundleIdentifier,
            identifier != Bundle.main.bundleIdentifier else { return false }
      return seen.insert(identifier).inserted
    }.sorted {
      ($0.localizedName ?? "").localizedStandardCompare($1.localizedName ?? "") == .orderedAscending
    }
  }

  var body: some View {
    VStack(alignment: .leading) {
      List(selection: $selection) {
        ForEach($ignoredApps) { $app in
          if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) {
            Label(
              title: {
                Text(NSWorkspace.shared.applicationName(url: url))
                  .padding(.horizontal, 5)
              },
              icon: {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
              }
            ).frame(height: 32).padding(.horizontal, 5)
          } else {
            Label(
              title: { Text(app).padding(.horizontal, 5) },
              icon: { Image(systemName: "questionmark.circle").imageScale(.large) }
            ).frame(height: 32).padding(.horizontal, 5)
          }
        }
      }.onDeleteCommand {
        remove(selection)
      }

      HStack {
        ControlGroup {
          Button("", systemImage: "plus") {
            isAdding = true
          }

          Button("", systemImage: "minus") {
            remove(selection)
          }
        }
        .frame(width: 50)
        .fileDialogDefaultDirectory(URL(fileURLWithPath: "/Applications", isDirectory: true))
        .fileImporter(
          isPresented: $isAdding,
          allowedContentTypes: [.application]
        ) { result in
          switch result {
          case .success(let appUrl):
            // Sandbox only allows reading apps outside /Applications
            // (e.g. ~/Applications) through the security-scoped URL.
            let isAccessing = appUrl.startAccessingSecurityScopedResource()
            defer {
              if isAccessing {
                appUrl.stopAccessingSecurityScopedResource()
              }
            }

            if let bundle = Bundle(path: appUrl.path),
               let bundleIdentifier = bundle.bundleIdentifier,
               !ignoredApps.contains(bundleIdentifier) {
              ignoredApps.append(bundleIdentifier)
            }
          case .failure:
            break
          }
        }

        Menu("Running apps") {
          ForEach(running, id: \.processIdentifier) { application in
            if let identifier = application.bundleIdentifier {
              Button {
                if !ignoredApps.contains(identifier) { ignoredApps.append(identifier) }
                selection = identifier
              } label: {
                Text(verbatim: application.localizedName ?? identifier)
              }
              .disabled(ignoredApps.contains(identifier))
            }
          }
        }
        .fixedSize()
        .accessibilityIdentifier("ignore-running-app")
        .onAppear(perform: refreshRunningApps)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in
          refreshRunningApps()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in
          refreshRunningApps()
        }

        Defaults.Toggle(key: .ignoreAllAppsExceptListed) {
          Text("IgnoredAllAppsExceptListed", tableName: "IgnoreSettings")
        }
      }

      Text("IgnoredAppsDescription", tableName: "IgnoreSettings")
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.gray)
        .controlSize(.small)
    }.padding()
  }

  private func remove(_ app: String?) {
    guard let app else { return }

    ignoredApps.removeAll(where: { $0 == app })
  }
}

#Preview {
  IgnoreApplicationsSettingsView()
    .environment(\.locale, .init(identifier: "en"))
}
