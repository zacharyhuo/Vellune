import Foundation
import Testing
@testable import VelluneCore

@Test func launcherCannotChangePrivacyOrRetentionSettings() throws {
  let name = "Vellune.Tests." + UUID().uuidString
  let preferences = try #require(UserDefaults(suiteName: name))
  let domain = name + ".arguments"
  defer { preferences.removeVolatileDomain(forName: domain) }
  let overrides: [String: Any] = [
    "unlockWithTouchID": false, "hideFromCapture": false, "ignoredApps": [],
    "ignoreAllAppsExceptListed": false, "ignoreRegexp": [], "ignoredPasteboardTypes": [],
    "notificationPreviews": true, "showRecentCopyInMenuBar": true, "typingEnabled": true,
    "historyExpiry": 1, "clipboardExpiry": 1, "historySize": 1, "clearOnQuit": true,
    "KeyboardShortcuts_clearHistory": "fake", "KeyboardShortcuts_pauseRecording": "fake", "panelTabs": [],
    "AppleLanguages": ["zh-Hans"], "AppleLocale": "zh_CN", "NSShowAllViews": false
  ]
  preferences.setVolatileDomain(overrides, forName: domain)
  LaunchPreferences.protect(preferences, domain: domain)
  LaunchPreferences.protect(preferences, domain: domain)
  let remaining = preferences.volatileDomain(forName: domain)
  #expect(Set(remaining.keys) == ["AppleLanguages", "AppleLocale", "NSShowAllViews"])
  #expect(remaining["AppleLanguages"] as? [String] == ["zh-Hans"])
  #expect(remaining["AppleLocale"] as? String == "zh_CN")
}

@Test func noArgumentDomainIsNeededForNormalStartup() throws {
  let name = "Vellune.Tests." + UUID().uuidString
  let preferences = try #require(UserDefaults(suiteName: name))
  LaunchPreferences.protect(preferences, domain: name)
  #expect(!preferences.volatileDomainNames.contains(name))
}
