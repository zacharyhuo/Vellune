import SwiftUI

/// Vellune is sandboxed. Ask only for permission to post events, never for
/// input monitoring or permission to read another app's UI.
enum Accessibility {
  static var granted: Bool { CGPreflightPostEventAccess() }

  static func request() {
    guard !granted, !CGRequestPostEventAccess(), !granted else { return }
    // After a previous denial macOS may not present its prompt again.
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
      NSWorkspace.shared.open(url)
    }
  }

  static func check() -> Bool {
    guard !granted else { return true }
    let alert = NSAlert()
    alert.messageText = AppLanguage.text("Allow Vellune to send keystrokes")
    alert.informativeText = AppLanguage.text("Accessibility instructions")
    alert.addButton(withTitle: AppLanguage.text("Open Settings…"))
    alert.addButton(withTitle: AppLanguage.text("Cancel"))
    if alert.runModal() == .alertFirstButtonReturn { request() }
    // Never replay the original request after a trip to System Settings.
    return false
  }
}

struct AccessibilityRow: View {
  @State private var granted = Accessibility.granted

  var body: some View {
    LabeledContent {
      if granted {
        Label("Allowed", systemImage: "checkmark.circle.fill")
          .foregroundStyle(.green)
      } else {
        Button("Allow…") {
          Accessibility.request()
          granted = Accessibility.granted
        }
        .buttonStyle(.glass)
      }
    } label: {
      VStack(alignment: .leading, spacing: 2) {
        Text("Accessibility")
        Text("Needed for direct paste and Type Text.")
          .font(.callout)
          .foregroundStyle(.secondary)
      }
    }
    .onAppear { granted = Accessibility.granted }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      granted = Accessibility.granted
    }
  }
}
