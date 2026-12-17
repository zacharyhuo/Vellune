import Foundation

// Based on https://www.craftappco.com/blog/2018/5/30/simple-throttling-in-swift.
@MainActor
final class Throttler {
  private let minimumDelay: Duration
  private var lastRun: ContinuousClock.Instant?
  private var pending: Task<Void, Never>?

  init(minimumDelay: Duration) {
    self.minimumDelay = minimumDelay
  }

  // Keep the newest query, measuring the interval from the last execution.
  func throttle(_ action: @escaping @MainActor () -> Void) {
    cancel()
    pending = Task {
      if let lastRun {
        let deadline = lastRun.advanced(by: minimumDelay)
        if deadline > ContinuousClock.now {
          try? await Task.sleep(until: deadline, clock: .continuous)
        }
      }
      guard !Task.isCancelled else { return }
      lastRun = ContinuousClock.now
      action()
    }
  }

  func cancel() {
    pending?.cancel()
    pending = nil
  }
}
