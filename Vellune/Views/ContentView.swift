import Defaults
import SwiftData
import SwiftUI

struct ContentView: View {
  @State private var appState = AppState.shared
  @State private var modifierFlags = ModifierFlags()
  @State private var scenePhase: ScenePhase = .background

  @FocusState private var searchFocused: Bool
  @Default(.glassEnabled) private var glass
  @Environment(\.accessibilityReduceTransparency) private var reduced

  var body: some View {
    @Bindable var history = appState.history
    ZStack {
      if !glass || reduced {
        Color(nsColor: .windowBackgroundColor)
      } else {
        GlassEffectView()
      }

      CardPanel(searchFocused: $searchFocused, query: $history.searchQuery)
        .background {
          // The system can choose a solid material. Keep the cards
          // visually distinct even with Reduce Transparency enabled.
          LinearGradient(colors: [Color.accentColor.opacity(0.10), Color.primary.opacity(0.065)],
                         startPoint: .topLeading, endPoint: .bottomTrailing)
          .allowsHitTesting(false)
        }
    }
    .environment(appState)
    .environment(modifierFlags)
    .environment(\.scenePhase, scenePhase)
    .onChange(of: appState.isEditingItem) { _, isEditingItem in
      // A sheet's text controls otherwise remain the logical focus target after
      // dismissal, preventing the popup's key handler from receiving shortcuts.
      searchFocused = !isEditingItem && appState.searchExpanded
    }
    .onChange(of: appState.searchExpanded) {
      if !appState.searchExpanded { searchFocused = false }
    }
    // An AppKit panel supplies its own key-window notifications.
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) {
      guard !appState.isEditingItem else { return }

      if let window = $0.object as? NSWindow,
         let bundleIdentifier = Bundle.main.bundleIdentifier,
         window.identifier == NSUserInterfaceItemIdentifier(bundleIdentifier) {
        scenePhase = .active
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) {
      guard !appState.isEditingItem else { return }

      if let window = $0.object as? NSWindow,
         let bundleIdentifier = Bundle.main.bundleIdentifier,
         window.identifier == NSUserInterfaceItemIdentifier(bundleIdentifier) {
        scenePhase = .background
      }
    }
  }
}

private struct GlassEffectView: NSViewRepresentable {
  func makeNSView(context: Context) -> NSGlassEffectView {
    let view = NSGlassEffectView()
    view.style = .regular
    return view
  }

  func updateNSView(_ view: NSGlassEffectView, context: Context) {}
}

#Preview {
  ContentView()
    .environment(\.locale, .init(identifier: "en"))
    .modelContainer(Storage.shared.container)
}
