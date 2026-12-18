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
          LinearGradient(colors: [.clear, Color.primary.opacity(0.065)],
                         startPoint: .top, endPoint: .bottom)
          .background(.tint.opacity(0.08))
          .allowsHitTesting(false)
        }
    }
    .modifier(AppAppearance())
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
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) {
      updatePhase(.active, for: $0)
    }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) {
      updatePhase(.background, for: $0)
    }
  }

  private func updatePhase(_ phase: ScenePhase, for notification: Notification) {
    guard !appState.isEditingItem, let window = notification.object as? NSWindow,
          let identifier = Bundle.main.bundleIdentifier,
          window.identifier == NSUserInterfaceItemIdentifier(identifier) else { return }
    scenePhase = phase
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
