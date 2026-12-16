import Foundation

nonisolated enum LaunchPreferences {
  /// Launch Services arguments live in a volatile domain above the saved
  /// application domain. Keep system settings such as AppleLanguages intact,
  /// but never let the launcher configure recording, disclosure or deletion.
  private static let protectedKeys: Set<String> = [
    "unlockWithTouchID", "hideFromCapture", "notificationPreviews", "notificationsEnabled",
    "showRecentCopyInMenuBar", "automaticUpdates", "typingEnabled", "batchEnabled",
    "pasteByDefault", "ignoreEvents", "ignoreOnlyNextEvent", "ignoreAllAppsExceptListed",
    "ignoredApps", "ignoreRegexp", "enabledPasteboardTypes", "ignoredPasteboardTypes",
    "clipboardExpiry", "historyExpiry", "historySize", "clearOnQuit", "clearSystemClipboard",
    "suppressClearAlert", "migrations", "panelTabs"
  ]

  static func protect(_ defaults: UserDefaults, domain: String = UserDefaults.argumentDomain) {
    let arguments = defaults.volatileDomain(forName: domain)
    let remaining = arguments.filter { !protectedKeys.contains($0.key) && !$0.key.hasPrefix("KeyboardShortcuts_") }
    guard remaining.count != arguments.count else { return }
    defaults.removeVolatileDomain(forName: domain)
    if !remaining.isEmpty {
      defaults.setVolatileDomain(remaining, forName: domain)
    }
  }
}
