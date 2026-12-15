import AppKit

enum Accessibility {
  /// Only ask on an explicit paste or type action. Plain copy and history
  /// browsing never require Accessibility or input monitoring.
  static func check() -> Bool {
    if CGPreflightPostEventAccess() { return true }
    return CGRequestPostEventAccess()
  }
}
