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

  private lazy var statusItem: NSStatusItem = {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    statusItem.autosaveName = "Vellune"
    statusItem.button?.identifier = .init("vellune-status")
    statusItem.button?.action = #selector(performStatusItemClick)
    statusItem.button?.image = NSImage(named: "VelluneMenu")
    statusItem.button?.imagePosition = .imageOnly
    statusItem.button?.target = self
    statusItem.button?.setAccessibilityIdentifier("vellune-status")
    // Menu bar managers use AXTitle as an identity. Never put live copy text in that key.
    statusItem.button?.setAccessibilityTitle("Vellune")
    return statusItem
  }()

  // VoiceOver needs a label even when the recent copy is hidden.
  private func updateStatusItemState() {
    let disabled = isStatusItemDisabled
    statusItem.button?.appearsDisabled = disabled
    var accessibilityLabel = AppLanguage.text("status_item_accessibility_label")
    if disabled {
      accessibilityLabel += " — \(AppLanguage.text("status_item_disabled_accessibility_suffix"))"
    }
    statusItem.button?.setAccessibilityLabel(accessibilityLabel)
  }

  private var isStatusItemDisabled: Bool {
    Defaults[.recordingMode].isPaused || Defaults[.enabledPasteboardTypes].isEmpty
  }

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
    AppState.shared.appDelegate = self

    Clipboard.shared.onNewCopy { History.shared.add($0) }

    Task {
      for await _ in Defaults.updates(.clipboardCheckInterval, initial: false) {
        if Storage.shared.canCapture { Clipboard.shared.start() }
      }
    }

    // A menu bar manager may temporarily hide or move the item. Only a
    // preference change should disable it across launches.
    Task {
      for await value in Defaults.updates(.showInStatusBar) {
        statusItem.isVisible = value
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
      for await _ in Defaults.updates(.showRecentCopyInMenuBar) { refreshMenuTitle() }
    }

    updateStatusItemState()
    Task {
      for await _ in Defaults.updates(.appLanguage, initial: false) { updateStatusItemState() }
    }
    Task {
      for await _ in Defaults.updates(.recordingMode) { updateStatusItemState() }
    }
    Task {
      for await _ in Defaults.updates(.enabledPasteboardTypes) { updateStatusItemState() }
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

  private func loadHistory(allowingKeychainInteraction: Bool = false) async {
    do {
      try await Storage.shared.prepare(allowingKeychainInteraction: allowingKeychainInteraction)
      if Storage.shared.needsSetup {
        let window = SetupWizard.makeWindow { [weak self] choices in
          try await self?.finishSetup(choices)
        }
        setupWindow = window
        window.delegate = self
        showSetupIfNeeded()
        return
      }
      Storage.shared.runHistoryMigrations()
      #if DEBUG
      if !History.isRunningUnitTests { try History.shared.load() }
      if PanelFixtures.placement != nil {
        PanelFixtures.present(in: panel)
        return
      }
      #else
      try History.shared.load()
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
      alert.messageText = AppLanguage.text("Vellune could not open your history.")
      let needsAccess = (error as? KeychainStore.Failure)?.needsAccess == true
      alert.informativeText = AppLanguage.text(needsAccess
        ? "Recording is paused. Unlock the history key in your login Keychain to continue."
        : "Recording is paused. Check your login Keychain and storage access, then retry."
      )
      alert.addButton(withTitle: AppLanguage.text(needsAccess ? "Unlock History…" : "Retry"))
      alert.addButton(withTitle: AppLanguage.text("Quit"))
      if alert.runModal() == .alertFirstButtonReturn {
        Task { await loadHistory(allowingKeychainInteraction: needsAccess) }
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
    Defaults[.appLanguage] = choices.language
    choices.placement.save()
    KeyboardShortcuts.Name.popup.shortcut = choices.shortcut
    PanelShortcuts.shared.reload()
    if choices.shortcut == nil { Defaults[.showInStatusBar] = true }
    if choices.launchAtLogin != LaunchAtLogin.isEnabled {
      LaunchAtLogin.isEnabled = choices.launchAtLogin
      if LaunchAtLogin.isEnabled != choices.launchAtLogin {
        let alert = NSAlert()
        alert.messageText = AppLanguage.text("Check Login Items in System Settings")
        alert.informativeText = AppLanguage.text("macOS needs your attention to change whether Vellune opens at login.")
        alert.addButton(withTitle: AppLanguage.text("Open Login Items"))
        alert.addButton(withTitle: AppLanguage.text("Close"))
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
        alert.messageText = AppLanguage.text("Some changes could not be saved.")
        alert.informativeText = AppLanguage.text("Quitting now will discard changes since the last successful save.")
        alert.addButton(withTitle: AppLanguage.text("Cancel"))
        alert.addButton(withTitle: AppLanguage.text("Quit Anyway"))
        sender.reply(toApplicationShouldTerminate: alert.runModal() == .alertSecondButtonReturn)
      }
    }
    return .terminateLater
  }

  @objc
  private func performStatusItemClick() {
    if showSetupIfNeeded() { return }
    let modifierFlags = (NSApp.currentEvent?.modifierFlags ?? [])
      .union(NSEvent.modifierFlags)
      .intersection(.deviceIndependentFlagsMask)

    if modifierFlags.contains(.option) {
      Clipboard.shared.setPaused(!Defaults[.recordingMode].isPaused, skipOne: modifierFlags.contains(.shift))

      return
    }

    panel.toggle(fromStatusItem: true)
  }

  func refreshMenuTitle() {
    let title = Defaults[.showRecentCopyInMenuBar] ? AppState.shared.menuIconText : ""
    guard let button = statusItem.button, button.title != title else { return }
    statusItem.length = title.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
    button.imagePosition = title.isEmpty ? .imageOnly : .imageLeft
    button.title = title
  }

  private func synchronizeMenuIconText() {
    _ = withObservationTracking {
      AppState.shared.menuIconText
    } onChange: {
      DispatchQueue.main.async {
        self.refreshMenuTitle()
        self.synchronizeMenuIconText()
      }
    }
  }
}
