import SwiftUI
import UniformTypeIdentifiers

/// The same native chooser is used by Ignore and the tab editor. The caller
/// owns the list, so selecting a tab source cannot change capture permissions.
struct ApplicationList<Trailing: View>: View {
  enum Context {
    case ignore(allowList: Bool)
    case tab

    var sourceID: String {
      switch self {
      case .ignore: "excluded-source"
      case .tab: "tab-source"
      }
    }

    var menuID: String {
      switch self {
      case .ignore: "ignore-running-app"
      case .tab: "tab-running-app"
      }
    }
  }

  @Binding var applications: [String]
  let context: Context
  @ViewBuilder let trailing: () -> Trailing

  @State private var isAdding = false
  @State private var selection: String?
  @State private var running: [NSRunningApplication] = []

  var body: some View {
    List(applications, id: \.self, selection: $selection) { identifier in
      Group {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) {
          Label {
            Text(verbatim: NSWorkspace.shared.applicationName(url: url))
          } icon: {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
              .resizable().frame(width: 22, height: 22)
          }
        } else {
          Label { Text(verbatim: identifier) } icon: { Image(systemName: "questionmark.app") }
        }
      }
      .frame(height: 32)
      .padding(.horizontal, 5)
      .accessibilityIdentifier(context.sourceID)
      .help(Text(verbatim: identifier))
    }
    .overlay {
      if applications.isEmpty { emptyView.allowsHitTesting(false) }
    }
    .onDeleteCommand(perform: remove)

    HStack {
      ControlGroup {
        Button("Add app", systemImage: "plus") { isAdding = true }
          .help(Text("Add app"))
        Button("Remove app", systemImage: "minus", action: remove)
          .disabled(selection == nil)
          .help(Text("Remove app"))
      }
      .labelStyle(.iconOnly)
      .frame(width: 54)
      .fileDialogDefaultDirectory(URL(filePath: "/Applications", directoryHint: .isDirectory))
      .fileImporter(isPresented: $isAdding, allowedContentTypes: [.application], allowsMultipleSelection: true) { result in
        guard let urls = try? result.get() else { return }
        for url in urls {
          let accessed = url.startAccessingSecurityScopedResource()
          defer { if accessed { url.stopAccessingSecurityScopedResource() } }
          guard let identifier = Bundle(url: url)?.bundleIdentifier else { continue }
          add(identifier)
        }
      }

      Menu("Running apps") {
        ForEach(running, id: \.processIdentifier) { app in
          if let identifier = app.bundleIdentifier {
            Button { add(identifier) } label: {
              Text(verbatim: app.localizedName ?? identifier)
            }
            .disabled(contains(identifier))
          }
        }
      }
      .fixedSize()
      .accessibilityIdentifier(context.menuID)
      .onAppear(perform: refresh)
      .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in
        refresh()
      }
      .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in
        refresh()
      }
      trailing()
    }
  }

  @ViewBuilder private var emptyView: some View {
    switch context {
    case .tab:
      ContentUnavailableView {
        Label("No apps selected", systemImage: "app.badge.plus")
      } description: {
        Text("Use + to choose one or more apps, or select a running app.")
      }
    case .ignore(let allowList):
      ContentUnavailableView {
        Label(allowList ? "No apps allowed" : "No apps excluded", systemImage: "app.dashed")
      } description: {
        Text(allowList ? "Nothing will be recorded until you add an app." :
               "Add a sensitive app to skip its future copies.")
      }
    }
  }

  private func contains(_ id: String) -> Bool {
    applications.contains { $0.caseInsensitiveCompare(id) == .orderedSame }
  }

  private func add(_ identifier: String) {
    guard !identifier.isEmpty, !contains(identifier) else { return }
    applications.append(identifier)
    selection = identifier
  }

  private func remove() {
    guard let selection else { return }
    applications.removeAll { $0 == selection }
    self.selection = nil
  }

  private func refresh() {
    var seen = Set<String>()
    running = NSWorkspace.shared.runningApplications.filter {
      guard $0.activationPolicy == .regular, let identifier = $0.bundleIdentifier,
            identifier != Bundle.main.bundleIdentifier else { return false }
      return seen.insert(identifier.lowercased()).inserted
    }.sorted {
      ($0.localizedName ?? "").localizedStandardCompare($1.localizedName ?? "") == .orderedAscending
    }
  }
}
