import Defaults
import KeyboardShortcuts
import LaunchAtLogin
import ServiceManagement
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  #if DEBUG
  nonisolated static let isTesting = CommandLine.arguments.contains("enable-testing")
  #else
  nonisolated static let isTesting = false
  #endif
  var panel: FloatingPanel!
  private var reopenAfterLaunch = false
  private var setupWindow: NSWindow?

  @objc
  private lazy var statusItem: NSStatusItem = {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    statusItem.behavior = .removalAllowed
    statusItem.button?.action = #selector(performStatusItemClick)
    statusItem.button?.image = Defaults[.menuIcon].image
    statusItem.button?.imagePosition = .imageLeft
    statusItem.button?.target = self
    statusItem.button?.setAccessibilityIdentifier("vellune-status")
    return statusItem
  }()

  // Base accessibility label for the status item; kept separate from the optional
  // dynamic `title` (recent copy text) so VoiceOver always announces something
  // meaningful even when that preference is off or the app is disabled.
  private func updateStatusItemAccessibilityLabel() {
    var accessibilityLabel = NSLocalizedString("status_item_accessibility_label", comment: "")
    if isStatusItemDisabled {
      accessibilityLabel += " — \(NSLocalizedString("status_item_disabled_accessibility_suffix", comment: ""))"
    }
    statusItem.button?.setAccessibilityLabel(accessibilityLabel)
  }

  private var isStatusItemDisabled: Bool {
    Defaults[.ignoreEvents] || Defaults[.enabledPasteboardTypes].isEmpty
  }

  private var statusItemVisibilityObserver: NSKeyValueObservation?

  func applicationWillFinishLaunching(_ notification: Notification) { // swiftlint:disable:this function_body_length
    #if DEBUG
    if Self.isTesting {
      // Start from a clean slate for the isolated testing preferences.
      UserDefaults.standard.removePersistentDomain(forName: Defaults.Keys.testingSuiteName)
      PanelFixtures.configure()
    }
    #endif

    // Strip launch overrides before the shortcut library reads its names.
    if !Self.isTesting { LaunchPreferences.protect(.standard) }
    // Bridge FloatingPanel via AppDelegate.
    AppState.shared.appDelegate = self

    Clipboard.shared.onNewCopy { History.shared.add($0) }

    Task {
      for await _ in Defaults.updates(.clipboardCheckInterval, initial: false) {
        if Storage.shared.canCapture { Clipboard.shared.restart() }
      }
    }

    statusItemVisibilityObserver = observe(\.statusItem.isVisible, options: .new) { _, change in
      if let newValue = change.newValue, Defaults[.showInStatusBar] != newValue {
        Defaults[.showInStatusBar] = newValue
      }
    }

    Task {
      for await value in Defaults.updates(.showInStatusBar) {
        statusItem.isVisible = value
      }
    }

    Task {
      for await value in Defaults.updates(.menuIcon, initial: false) {
        statusItem.button?.image = value.image
      }
    }

    HistoryAccess.shared.observeWindows()
    synchronizeMenuIconText()
    Task {
      for await _ in Defaults.updates(.unlockWithTouchID) { refreshMenuTitle() }
    }
    Task {
      for await _ in Defaults.updates(.hideFromCapture) { refreshMenuTitle() }
    }
    Task {
      for await value in Defaults.updates(.showRecentCopyInMenuBar) {
        if value {
          statusItem.button?.title = AppState.shared.menuIconText
        } else {
          statusItem.button?.title = ""
        }
      }
    }

    updateStatusItemAccessibilityLabel()

    Task {
      for await _ in Defaults.updates(.ignoreEvents) {
        statusItem.button?.appearsDisabled = isStatusItemDisabled
        updateStatusItemAccessibilityLabel()
      }
    }

    Task {
      for await _ in Defaults.updates(.enabledPasteboardTypes) {
        statusItem.button?.appearsDisabled = isStatusItemDisabled
        updateStatusItemAccessibilityLabel()
      }
    }
  }

  func applicationDidFinishLaunching(_ aNotification: Notification) {
    panel = FloatingPanel(
      identifier: Bundle.main.bundleIdentifier ?? "io.github.zacharyhuo.Vellune",
      statusBarButton: statusItem.button,
      onClose: { AppState.shared.popup.reset() }
    ) {
      ContentView()
    }

    Task { await loadHistory() }
  }

  private func loadHistory() async {
    do {
      try await Storage.shared.prepare()
      if Storage.shared.needsSetup {
        let window = SetupWizard.makeWindow { [weak self] choices in
          try await self?.finishSetup(choices)
        }
        setupWindow = window
        window.delegate = self
        showSetupIfNeeded()
        return
      }
      migrateUserDefaults()
      #if DEBUG
      if !History.isRunningUnitTests { try await History.shared.load() }
      #else
      try await History.shared.load()
      #endif
      #if DEBUG
      if PanelFixtures.placement != nil {
        PanelFixtures.present(in: panel)
        return
      }
      #endif
      Clipboard.shared.start()
      Retention.shared.start()
      if reopenAfterLaunch {
        reopenAfterLaunch = false
        panel.open()
      }
      SoftwareUpdater.shared.checkForUpdates(automatic: true)
    } catch {
      let alert = NSAlert()
      alert.messageText = String(localized: "Vellune could not open your history.")
      alert.informativeText = String(localized: "Recording is paused. Check your login Keychain and storage access, then retry.")
      alert.addButton(withTitle: String(localized: "Retry"))
      alert.addButton(withTitle: String(localized: "Quit"))
      if alert.runModal() == .alertFirstButtonReturn {
        Task { await loadHistory() }
      } else {
        NSApp.terminate(nil)
      }
    }
  }

  @discardableResult
  func showSetupIfNeeded() -> Bool {
    guard let setupWindow else { return false }
    setupWindow.makeKeyAndOrderFront(nil)
    NSApp.activate()
    return true
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    guard sender === setupWindow else { return true }
    // Closing before Finish quits without enabling clipboard capture.
    NSApp.terminate(nil)
    return false
  }

  private func finishSetup(_ choices: SetupChoices) async throws {
    try await Storage.shared.finishSetup(protected: choices.encrypt)
    Defaults[choices.layout.positionPreference] = choices.position
    Defaults[.panelLayout] = choices.layout
    KeyboardShortcuts.Name.popup.shortcut = choices.shortcut
    PanelShortcuts.shared.reload()
    if choices.shortcut == nil { Defaults[.showInStatusBar] = true }
    if choices.launchAtLogin != LaunchAtLogin.isEnabled {
      LaunchAtLogin.isEnabled = choices.launchAtLogin
      if LaunchAtLogin.isEnabled != choices.launchAtLogin {
        let alert = NSAlert()
        alert.messageText = String(localized: "Check Login Items in System Settings")
        alert.informativeText = String(localized: "macOS needs your attention to change whether Vellune opens at login.")
        alert.addButton(withTitle: String(localized: "Open Login Items"))
        alert.addButton(withTitle: String(localized: "Close"))
        if alert.runModal() == .alertFirstButtonReturn { SMAppService.openSystemSettingsLoginItems() }
      }
    }
    // Copies made while deciding on privacy settings stay outside history.
    Clipboard.shared.discardPendingCopy()
    setupWindow?.orderOut(nil)
    setupWindow = nil
    reopenAfterLaunch = true
    await loadHistory()
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if showSetupIfNeeded() { return true }
    // AppKit can report a completed launch before the asynchronous store
    // opens. A Finder reopen during that interval must not be lost.
    if !Storage.shared.ready {
      reopenAfterLaunch = true
    } else {
      panel.toggle()
    }
    return true
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    let storage = Storage.shared
    guard !storage.busy else { return .terminateCancel }
    guard storage.ready, !Self.isTesting else { return .terminateNow }
    if Defaults[.clearOnQuit] { AppState.shared.history.clear() }
    if !storage.isProtected && !storage.writeFailed {
      storage.commitChanges()
      if !storage.writeFailed { return .terminateNow }
    }
    Task {
      if await storage.flush() {
        sender.reply(toApplicationShouldTerminate: true)
      } else {
        let alert = NSAlert()
        alert.messageText = String(localized: "Some changes could not be saved.")
        alert.informativeText = String(localized: "Quitting now will discard changes since the last successful save.")
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.addButton(withTitle: String(localized: "Quit Anyway"))
        sender.reply(toApplicationShouldTerminate: alert.runModal() == .alertSecondButtonReturn)
      }
    }
    return .terminateLater
  }

  private func ensureMigration(key: String, _ action: () -> Void) {
    if Defaults[.migrations][key] != true {
      action()
      Defaults[.migrations][key] = true
    }
  }

  @MainActor
  private func migrateUserDefaults() {
    ensureMigration(key: "2026-08-12-cleanup-orphaned-history-item-contents") {
      _ = try? Storage.shared.cleanupOrphanedContents()
    }

    ensureMigration(key: "2026-08-31-sanitize-history-item-titles") {
      _ = try? Storage.shared.sanitizeTitles()
    }

    ensureMigration(key: "2026-09-15-remove-unpersistable-contents") {
      _ = try? Storage.shared.removeUnpersistableContents()
    }
  }

  @objc
  private func performStatusItemClick() {
    if showSetupIfNeeded() { return }
    let modifierFlags = (NSApp.currentEvent?.modifierFlags ?? [])
      .union(NSEvent.modifierFlags)
      .intersection(.deviceIndependentFlagsMask)

    if modifierFlags.contains(.option) {
      Clipboard.shared.setPaused(!Defaults[.ignoreEvents], skipOne: modifierFlags.contains(.shift))

      return
    }

    panel.toggle(fromStatusItem: true)
  }

  func refreshMenuTitle() {
    statusItem.button?.title = Defaults[.showRecentCopyInMenuBar] ? AppState.shared.menuIconText : ""
  }

  private func synchronizeMenuIconText() {
    _ = withObservationTracking {
      AppState.shared.menuIconText
    } onChange: {
      DispatchQueue.main.async {
        if Defaults[.showRecentCopyInMenuBar] {
          self.statusItem.button?.title = AppState.shared.menuIconText
        }
        self.synchronizeMenuIconText()
      }
    }
  }
}
