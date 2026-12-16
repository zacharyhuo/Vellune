import Defaults
import SwiftUI

@Observable
final class PreviewController {
  private(set) var isOpen = false
  private var autoOpenEnabled = false
  private var autoOpenSuppressed = false
  private var autoOpenTask: Task<Void, Never>?

  func togglePreview() {
    guard isOpen || AppState.shared.navigator.leadHistoryItem != nil else { return }
    cancelAutoOpen()
    autoOpenSuppressed = isOpen
    let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15), completionCriteria: .removed) {
      isOpen.toggle()
    } completion: {
      // Re-anchor after the inspector reaches its final width.
      let app = AppState.shared
      guard !app.popup.isClosed() else { return }
      app.navigator.scrollTarget = app.navigator.leadSelection
    }
  }

  func startAutoOpen() {
    cancelAutoOpen()
    guard autoOpenEnabled, !autoOpenSuppressed, !isOpen, Defaults[.previewCards],
          AppState.shared.navigator.leadHistoryItem != nil else { return }
    autoOpenTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(Defaults[.previewDelay]))
      guard let self, !Task.isCancelled, !isOpen, Defaults[.previewCards] else { return }
      togglePreview()
    }
  }

  func cancelAutoOpen() {
    autoOpenTask?.cancel()
    autoOpenTask = nil
  }

  func enableAutoOpen() { autoOpenEnabled = true }

  func disableAutoOpen() {
    autoOpenEnabled = false
    cancelAutoOpen()
  }

  func resetAutoOpenSuppression() { autoOpenSuppressed = false }

  func reset() {
    cancelAutoOpen()
    autoOpenSuppressed = false
    isOpen = false
  }
}
