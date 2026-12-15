import AppKit
import Defaults
import LocalAuthentication

@MainActor
final class HistoryAccess {
  static let shared = HistoryAccess()
  typealias Evaluation = @MainActor (LAContext, String) async throws -> Bool
  private var context: LAContext?
  private let evaluate: Evaluation

  init(evaluate: @escaping Evaluation = { request, reason in
    try await request.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
  }) {
    self.evaluate = evaluate
  }

  var authenticating: Bool { context != nil }

  /// Text in the menu bar or Notification Center can outlive the panel.
  /// During migration neither the old nor the new store may expose it.
  static var permitsExternalPreview: Bool {
    let storage = Storage.shared
    return storage.canCapture && !storage.isProtected && !storage.cleanupPending
      && !Defaults[.unlockWithTouchID] && !Defaults[.hideFromCapture]
  }

  // No long-lived unlock flag. A successful evaluation authorizes a single
  // presentation or Shortcuts invocation and is never used to read Keychain.
  func authenticate(force: Bool = false) async -> Bool {
    guard force || Defaults[.unlockWithTouchID] else { return true }
    guard context == nil else { return false }
    let request = LAContext()
    context = request
    defer {
      request.invalidate()
      if context === request { context = nil }
    }
    let reason = String(localized: "Unlock your Vellune history")
    do {
      let allowed = try await evaluate(request, reason)
      return context === request && allowed
    } catch {
      return false
    }
  }

  func authorizeIntent() async throws {
    guard Storage.shared.canCapture, await authenticate(), Storage.shared.canCapture else {
      throw AppIntentError.unavailable
    }
  }

  func cancel() {
    context?.invalidate()
    context = nil
  }

  func protect(_ window: NSWindow) {
    // Advisory only. Modern ScreenCaptureKit clients may ignore sharingType.
    window.sharingType = Defaults[.hideFromCapture] ? .none : .readOnly
  }

  func observeWindows() {
    Task {
      for await _ in Defaults.updates(.hideFromCapture) {
        for window in NSApp.windows { protect(window) }
      }
    }
    Task {
      for await notification in NotificationCenter.default.notifications(named: NSWindow.didBecomeKeyNotification) {
        if let window = notification.object as? NSWindow { protect(window) }
      }
    }
    Task {
      for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.sessionDidResignActiveNotification) {
        secureSession()
      }
    }
    Task {
      for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.screensDidSleepNotification) {
        secureSession()
      }
    }
  }

  private func secureSession() {
    cancel()
    UserTyping.shared.cancel()
    guard Defaults[.unlockWithTouchID] else { return }
    AppState.shared.appDelegate?.panel?.dismissImmediately()
    AppState.shared.closePreferences()
  }
}
