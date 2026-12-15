import AppKit
import Defaults
import Observation

/// A fork must not install upstream binaries. Look up only public release
/// metadata with a cookie-free, cache-free session. Downloads stay user-initiated.
@Observable
final class SoftwareUpdater {
  static let shared = SoftwareUpdater()
  private let releases = URL(string: "https://github.com/zacharyhuo/Vellune/releases")!
  var automaticallyChecksForUpdates = Defaults[.automaticUpdates] {
    didSet { Defaults[.automaticUpdates] = automaticallyChecksForUpdates }
  }
  private(set) var checking = false

  func checkForUpdates(automatic: Bool = false) {
    if automatic {
      guard automaticallyChecksForUpdates, !AppDelegate.isTesting,
            Date.now.timeIntervalSince(Defaults[.lastUpdateCheck]) > 86_400 else { return }
    }
    guard !checking else { return }
    checking = true
    Task {
      defer { checking = false }
      let alert = NSAlert()
      let api = URL(string: "https://api.github.com/repos/zacharyhuo/Vellune/releases/latest")!
      let session = URLSession(configuration: .ephemeral)
      defer { session.finishTasksAndInvalidate() }
      do {
        let (data, response) = try await session.data(from: api)
        let status = (response as? HTTPURLResponse)?.statusCode
        var newer = false
        if status == 200 {
          let release = try JSONDecoder().decode(Release.self, from: data)
          let version = String(release.tag_name.drop(while: { $0 == "v" }))
          let installed = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
          newer = version.compare(installed, options: .numeric) == .orderedDescending
        } else if status != 404 {
          throw URLError(.badServerResponse)
        }
        Defaults[.lastUpdateCheck] = .now
        if automatic && !newer { return }
        alert.messageText = newer ? String(localized: "A new version of Vellune is available.")
                                  : String(localized: "No newer release is available.")
      } catch {
        if automatic { return }
        alert.messageText = String(localized: "Could not check for updates.")
      }
      alert.addButton(withTitle: String(localized: "View releases"))
      alert.addButton(withTitle: String(localized: "Close"))
      if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(releases) }
    }
  }

  private struct Release: Decodable { let tag_name: String }
}
