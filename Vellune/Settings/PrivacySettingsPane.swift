import AppKit
import Defaults
import SwiftUI

struct PrivacySettingsPane: View {
  @State private var storage = Storage.shared
  @State private var confirming = false
  @State private var failed = false
  @State private var authenticating = false
  @Default(.unlockWithTouchID) private var requireUnlock
  @Default(.notificationPreviews) private var previews
  @Default(.notificationsEnabled) private var notifications
  @Default(.hideFromCapture) private var hideFromCapture
  @Default(.clipboardExpiry) private var clipboardExpiry
  @Default(.historyExpiry) private var historyExpiry

  var body: some View {
    Form {
      Section {
        Toggle("Require Touch ID or Mac password", isOn: Binding(
          get: { requireUnlock },
          set: { newValue in
            authenticating = true
            Task {
              if await HistoryAccess.shared.authenticate(force: true) {
                requireUnlock = newValue
                if newValue { redact() }
              }
              authenticating = false
            }
          }
        ))
        .accessibilityIdentifier("require-unlock")
        Toggle("Hide windows from screen capture when supported", isOn: $hideFromCapture)
          .onChange(of: hideFromCapture) { if hideFromCapture { redact() } }
        Toggle("Include text in notifications", isOn: $previews)
          .disabled(!notifications || requireUnlock || hideFromCapture || storage.isProtected)
          .onChange(of: previews) { if !previews { Notifier.redact() } }
      } footer: {
        Text("Unlock is independent of storage. Modern screen recorders may ignore macOS window sharing restrictions. Close Vellune before sharing sensitive content.")
      }

      Section {
        Toggle("Store history in the login Keychain", isOn: Binding(
          get: { storage.isProtected },
          set: { _ in confirming = true }
        ))
        .disabled(storage.cleanupPending || AppDelegate.isTesting)
        .accessibilityIdentifier("keychain-history")
        if storage.busy {
          ProgressView("Moving history…").controlSize(.small)
        }
        if storage.cleanupPending {
          LabeledContent {
            Button("Retry") { Task { await storage.cleanRetiredStore() } }
          } label: {
            Label("The previous store has not been removed.", systemImage: "exclamationmark.triangle")
              .foregroundStyle(.orange)
          }
        }
        if storage.writeFailed {
          LabeledContent {
            Button("Retry") { storage.commitChanges() }
          } label: {
            Label("Some changes could not be saved.", systemImage: "exclamationmark.triangle")
              .foregroundStyle(.orange)
          }
        }
      } footer: {
        Text("Small records stay in Keychain. Larger records use local AES-GCM encryption with keys held in Keychain. No iCloud sync. Privacy options hide clipboard text in notifications and the menu bar.")
      }

      Section {
        Picker("Clear system clipboard", selection: $clipboardExpiry) {
          Text("Off").tag(0)
          Text("After 15 seconds").tag(15)
          Text("After 30 seconds").tag(30)
          Text("After 1 minute").tag(60)
          Text("After 5 minutes").tag(300)
          Text("After 15 minutes").tag(900)
          Text("After 1 hour").tag(3600)
        }
        Picker("Remove unpinned history", selection: $historyExpiry) {
          Text("Off").tag(0)
          Text("After 5 minutes").tag(300)
          Text("After 1 hour").tag(3600)
          Text("After 1 day").tag(86400)
          Text("After 7 days").tag(604800)
          Text("After 30 days").tag(2592000)
        }
      } header: {
        Text("Automatic clearing")
      } footer: {
        Text("System clearing applies only to the last recorded copy while Vellune runs. History expiry uses each item’s last copy time and may remove existing items immediately.")
      }
    }
    .formStyle(.grouped)
    .frame(width: 600, height: 530)
    .disabled(authenticating || storage.busy)
    .confirmationDialog(storage.isProtected ? "Move history to an unencrypted local database?" : "Move history to Keychain?",
                        isPresented: $confirming, titleVisibility: .visible) {
      Button("Move history") { migrate() }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Recording will pause during migration. The previous store is removed only after the new copy is verified. Existing backups are not erased.")
    }
    .alert("Could not move history.", isPresented: $failed) {
      Button("Close", role: .cancel) {}
    } message: {
      Text("Check Keychain access and available disk space. Vellune does not fall back to an unprotected store.")
    }
  }

  private func redact() {
    Notifier.redact()
    AppState.shared.appDelegate?.refreshMenuTitle()
  }

  private func migrate() {
    Task {
      authenticating = true
      defer { authenticating = false }
      guard await HistoryAccess.shared.authenticate() else { return }
      AppState.shared.popup.close(immediate: true)
      AppState.shared.navigator.select()
      do {
        try await storage.changeProtection()
        Clipboard.shared.discardPendingCopy()
        if storage.isProtected { redact() }
        AppState.shared.history.resetFilters()
        try await AppState.shared.history.load()
        AppState.shared.appDelegate?.refreshMenuTitle()
      } catch {
        failed = true
      }
    }
  }
}
