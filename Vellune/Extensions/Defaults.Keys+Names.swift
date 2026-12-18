import AppKit
import Defaults
import SwiftUI

nonisolated enum RecordingMode: String, Defaults.Serializable {
  case active, paused, skipNext

  var isPaused: Bool { self != .active }

  // Migrate only saved preferences. An old one-copy skip also set the pause flag.
  static func migrate(in defaults: UserDefaults, domain: String) {
    guard defaults.object(forKey: "recordingMode") == nil else { return }
    let saved = defaults.persistentDomain(forName: domain)
    let mode: Self
    if saved?["ignoreOnlyNextEvent"] as? Bool == true {
      mode = .skipNext
    } else {
      mode = saved?["ignoreEvents"] as? Bool == true ? .paused : .active
    }
    defaults.set(mode.rawValue, forKey: "recordingMode")
  }
}

nonisolated struct StorageType: Sendable {
  static let files = StorageType(types: [.fileURL])
  static let images = StorageType(types: [.png, .tiff, .jpeg, .heic])
  static let text = StorageType(types: [.html, .rtf, .string])
  static let all = StorageType(types: files.types + images.types + text.types)

  var types: [NSPasteboard.PasteboardType]
}

nonisolated extension Defaults.Keys {
#if DEBUG
  // UI Tests bundle preferences
  static let testingSuiteName = "\(Bundle.main.bundleIdentifier ?? "io.github.zacharyhuo.Vellune").uitests"
#endif

  nonisolated(unsafe) private static let preferencesSuite: UserDefaults = {
    #if DEBUG
    if AppDelegate.isTesting, let suite = UserDefaults(suiteName: testingSuiteName) {
      return suite
    }
    #endif
    let defaults = UserDefaults.standard
    LaunchPreferences.protect(defaults)
    if let domain = Bundle.main.bundleIdentifier { RecordingMode.migrate(in: defaults, domain: domain) }
    return defaults
  }()

  static let accent = Key<Accent>("accent", default: .vellune, suite: preferencesSuite)
  static let customAccent = Key<Color>("customAccent", default: .teal, suite: preferencesSuite)
  static let appLanguage = Key<AppLanguage>("appLanguage", default: .system, suite: preferencesSuite)
  static let notificationsEnabled = Key<Bool>("notificationsEnabled", default: false, suite: preferencesSuite)
  static let notificationPreviews = Key<Bool>("notificationPreviews", default: false, suite: preferencesSuite)
  static let automaticUpdates = Key<Bool>("automaticUpdates", default: false, suite: preferencesSuite)
  static let lastUpdateCheck = Key<Date>("lastUpdateCheck", default: .distantPast, suite: preferencesSuite)
  static let panelLayout = Key<PanelLayout>("panelLayout", default: .horizontal, suite: preferencesSuite)
  static let placement = Key<PanelPosition>("placement", default: .center, suite: preferencesSuite)
  static let verticalPlacement = Key<PanelPosition>("verticalPlacement", default: .center, suite: preferencesSuite)
  static let panelTabs = Key<PanelTabs>("panelTabs", default: PanelTabs(), suite: preferencesSuite)
  static let previewCards = Key<Bool>("previewCards", default: true, suite: preferencesSuite)
  static let previewOnLeft = Key<Bool>("previewOnLeft", default: false, suite: preferencesSuite)
  static let glassEnabled = Key<Bool>("glassEnabled", default: true, suite: preferencesSuite)
  static let centerSize = panelSize("centerSize", .horizontal, .center)
  static let horizontalSize = panelSize("horizontalSize", .horizontal, .bottom)
  static let verticalCenterSize = panelSize("verticalCenterSize", .vertical, .center)
  static let verticalSize = panelSize("verticalSize", .vertical, .right)

  private static func panelSize(_ key: String, _ layout: PanelLayout, _ position: PanelPosition) -> Key<NSSize> {
    Key(key, default: PanelPlacement(layout: layout, position: position).defaultSize, suite: preferencesSuite)
  }

  static let hideFromCapture = Key<Bool>("hideFromCapture", default: false, suite: preferencesSuite)
  static let unlockWithTouchID = Key<Bool>("unlockWithTouchID", default: false, suite: preferencesSuite)
  static let clipboardExpiry = Key<Int>("clipboardExpiry", default: 0, suite: preferencesSuite)
  static let historyExpiry = Key<Int>("historyExpiry", default: 0, suite: preferencesSuite)
  static let batchEnabled = Key<Bool>("batchEnabled", default: false, suite: preferencesSuite)
  static let batchSeparator = Key<BatchSeparator>("batchSeparator", default: .newline, suite: preferencesSuite)
  static let typingEnabled = Key<Bool>("typingEnabled", default: false, suite: preferencesSuite)
  static let clearOnQuit = Key<Bool>("clearOnQuit", default: false, suite: preferencesSuite)
  static let clearSystemClipboard = Key<Bool>("clearSystemClipboard", default: false, suite: preferencesSuite)
  static let clipboardCheckInterval = Key<Double>("clipboardCheckInterval", default: 0.5, suite: preferencesSuite)
  static let enabledPasteboardTypes = Key<Set<NSPasteboard.PasteboardType>>(
    "enabledPasteboardTypes", default: Set(StorageType.all.types), suite: preferencesSuite
  )
  static let highlightMatch = Key<HighlightMatch>("highlightMatch", default: .bold, suite: preferencesSuite)
  static let ignoreAllAppsExceptListed = Key<Bool>("ignoreAllAppsExceptListed", default: false, suite: preferencesSuite)
  static let recordingMode = Key<RecordingMode>("recordingMode", default: .active, suite: preferencesSuite)
  static let ignoreRegexp = Key<[String]>("ignoreRegexp", default: [], suite: preferencesSuite)
  static let ignoredApps = Key<[String]>("ignoredApps", default: [], suite: preferencesSuite)
  static let migrations = Key<[String: Bool]>("migrations", default: [:], suite: preferencesSuite)
  static let pasteByDefault = Key<Bool>("pasteByDefault", default: false, suite: preferencesSuite)
  static let pinOrder = Key<PinOrder>("pinOrder", default: PinOrder(), suite: preferencesSuite)
  static let pinTo = Key<PinsPosition>("pinTo", default: .top, suite: preferencesSuite)
  static let popupScreen = Key<Int>("popupScreen", default: 0, suite: preferencesSuite)
  static let removeFormattingByDefault = Key<Bool>("removeFormattingByDefault", default: false, suite: preferencesSuite)
  static let searchMode = Key<Search.Mode>("searchMode", default: .exact, suite: preferencesSuite)
  static let showFooter = Key<Bool>("showFooter", default: true, suite: preferencesSuite)
  static let showInStatusBar = Key<Bool>("showInStatusBar", default: true, suite: preferencesSuite)
  static let showRecentCopyInMenuBar = Key<Bool>("showRecentCopyInMenuBar", default: false, suite: preferencesSuite)
  static let showSpecialSymbols = Key<Bool>("showSpecialSymbols", default: false, suite: preferencesSuite)
  static let size = Key<Int>("historySize", default: 200, suite: preferencesSuite)
  static let sortBy = Key<Sorter.By>("sortBy", default: .lastCopiedAt, suite: preferencesSuite)
  static let suppressClearAlert = Key<Bool>("suppressClearAlert", default: false, suite: preferencesSuite)
  static let showApplicationIcons = Key<Bool>("showApplicationIcons", default: true, suite: preferencesSuite)
  static let showHexColorSwatch = Key<Bool>("showHexColorSwatch", default: true, suite: preferencesSuite)
}

nonisolated extension PanelPosition: Defaults.Serializable {}

nonisolated extension PanelLayout: Defaults.Serializable {
  var positionPreference: Defaults.Key<PanelPosition> {
    self == .horizontal ? .placement : .verticalPlacement
  }
}

nonisolated extension PanelPlacement {
  static var current: Self {
    let layout = Defaults[.panelLayout]
    return Self(layout: layout, position: Defaults[layout.positionPreference])
  }

  func save() {
    Defaults[layout.positionPreference] = position
    Defaults[.panelLayout] = layout
  }

  var sizePreference: Defaults.Key<NSSize> {
    switch layout {
    case .horizontal: position == .center ? .centerSize : .horizontalSize
    case .vertical: position == .center ? .verticalCenterSize : .verticalSize
    }
  }
}

nonisolated extension BatchSeparator: Defaults.Serializable {}
nonisolated extension PanelTabs: Defaults.Serializable {}
