import AppKit
import Defaults

/// Independent one-shot deadlines. No periodic full-history scan and no
/// persistent copy of the current system clipboard or its change counter.
@MainActor
final class Retention {
  static let shared = Retention()

  private var pasteboardTimer: Timer?
  private var historyTimer: Timer?
  private var latest: (count: Int, date: Date)?
  private var observing = false

  func start() {
    guard !observing else { return }
    observing = true
    Task {
      for await _ in Defaults.updates(.clipboardExpiry) { reschedulePasteboard() }
    }
    Task {
      for await _ in Defaults.updates(.historyExpiry) { rescheduleHistory() }
    }
    Task {
      for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification) {
        reschedulePasteboard()
        rescheduleHistory()
      }
    }
  }

  func observedCopy(changeCount: Int, date: Date = .now) {
    latest = (changeCount, date)
    reschedulePasteboard()
  }

  func invalidatePasteboard() {
    latest = nil
    pasteboardTimer?.invalidate()
    pasteboardTimer = nil
  }

  private func reschedulePasteboard() {
    pasteboardTimer?.invalidate()
    pasteboardTimer = nil
    guard let latest,
          let deadline = ClipboardDeadline(changeCount: latest.count, copiedAt: latest.date,
                                           interval: Defaults[.clipboardExpiry]) else { return }
    let pasteboard = NSPasteboard.general
    guard pasteboard.changeCount == deadline.changeCount else {
      invalidatePasteboard()
      return
    }
    if deadline.shouldClear(at: .now, currentCount: pasteboard.changeCount) {
      pasteboard.clearContents()
      invalidatePasteboard()
      return
    }
    pasteboardTimer = schedule(at: deadline.expires) { [weak self] in self?.reschedulePasteboard() }
  }

  func rescheduleHistory() {
    historyTimer?.invalidate()
    historyTimer = nil
    let interval = Defaults[.historyExpiry]
    guard interval > 0 else { return }
    guard Storage.shared.canCapture, !AppState.shared.isEditingItem else {
      historyTimer = schedule(at: .now + 2) { [weak self] in self?.rescheduleHistory() }
      return
    }
    History.shared.expireHistory(interval: interval, now: .now)
    guard let next = History.shared.nextExpiry(interval: interval) else { return }
    historyTimer = schedule(at: next) { [weak self] in self?.rescheduleHistory() }
  }

  private func schedule(at date: Date, action: @escaping @MainActor @Sendable () -> Void) -> Timer {
    let timer = Timer(fire: date, interval: 0, repeats: false) { _ in
      MainActor.assumeIsolated { action() }
    }
    RunLoop.main.add(timer, forMode: .common)
    return timer
  }
}
