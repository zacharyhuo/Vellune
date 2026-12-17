import AppKit

/// Resolve the name and icon on first display. A time-based refresh also
/// handles installed or removed apps without tracking every bundle on disk.
final class ApplicationImage {
  private static let fallback = NSImage(
    systemSymbolName: "questionmark.app.dashed",
    accessibilityDescription: nil
  )!

  let bundleIdentifier: String?
  private var image: NSImage?
  private var name: String?
  private var nextRefresh = Date.distantPast

  init(bundleIdentifier: String?) {
    self.bundleIdentifier = bundleIdentifier
  }

  var nsImage: NSImage {
    refreshIfNeeded()
    return image ?? Self.fallback
  }

  var displayName: String? {
    refreshIfNeeded()
    return name
  }

  private func refreshIfNeeded() {
    guard let bundleIdentifier, Date.now >= nextRefresh else { return }
    let workspace = NSWorkspace.shared
    guard let url = workspace.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
      image = nil
      name = nil
      nextRefresh = .now + 60
      return
    }
    name = workspace.applicationName(url: url)
    image = workspace.icon(forFile: url.path(percentEncoded: false))
    nextRefresh = .now + 900
  }
}
