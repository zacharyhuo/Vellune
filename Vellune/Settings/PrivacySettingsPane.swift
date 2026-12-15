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
        ExpiryPicker(history: false, interval: $clipboardExpiry)
        ExpiryPicker(history: true, interval: $historyExpiry)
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

private struct ExpiryPicker: View {
  let history: Bool
  @Binding var interval: Int
  @State private var choice = 0
  @State private var editing = false
  @State private var draft = ""
  @State private var pending = 0
  @State private var confirming = false

  private var choices: [(Int, LocalizedStringKey)] {
    if history {
      return [
        (300, "After 5 minutes"), (3600, "After 1 hour"), (86400, "After 1 day"),
        (604800, "After 7 days"), (2592000, "After 30 days")
      ]
    }
    return [
      (15, "After 15 seconds"), (30, "After 30 seconds"), (60, "After 1 minute"),
      (300, "After 5 minutes"), (900, "After 15 minutes"), (3600, "After 1 hour")
    ]
  }

  private var title: LocalizedStringKey {
    history ? "Remove unpinned history" : "Clear system clipboard"
  }

  var body: some View {
    Picker(title, selection: $choice) {
      Text("Off").tag(0)
      ForEach(choices, id: \.0) { entry in
        Text(entry.1).tag(entry.0)
      }
      if interval > 0 && !choices.contains(where: { $0.0 == interval }) {
        Text("\(interval) seconds").tag(interval)
      }
      Divider()
      Text("Custom…").tag(-1)
    }
    .accessibilityIdentifier(history ? "history-expiry" : "clipboard-expiry")
    .onChange(of: interval, initial: true) { choice = interval }
    .onChange(of: choice) {
      select(choice)
      // A pending confirmation or custom editor keeps the old value active.
      choice = interval
    }
    .alert(title, isPresented: $editing) {
      TextField("Seconds", text: $draft)
      Button("Cancel", role: .cancel) {}
      Button("Apply") {
        if let seconds = ClipboardDeadline.customSeconds(draft) { select(seconds) }
      }
      .keyboardShortcut(.defaultAction)
      .disabled(ClipboardDeadline.customSeconds(draft) == nil)
    } message: {
      Text("Enter a whole number of seconds.")
    }
    .confirmationDialog("Remove older unpinned items now?", isPresented: $confirming, titleVisibility: .visible) {
      Button("Apply and remove", role: .destructive) { interval = pending }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Some items are already older than this limit. This action can’t be undone.")
    }
  }

  private func select(_ value: Int) {
    guard value != interval else { return }
    if value == -1 {
      draft = interval == 0 ? "" : String(interval)
      editing = true
    } else if history, value > 0, let next = History.shared.nextExpiry(interval: value), next <= .now {
      pending = value
      confirming = true
    } else {
      interval = value
    }
  }
}
