import Defaults
import SwiftData
import SwiftUI

struct ContentView: View {
  @State private var appState = AppState.shared
  @State private var modifierFlags = ModifierFlags()
  @State private var scenePhase: ScenePhase = .background

  @FocusState private var searchFocused: Bool
  @Default(.useCards) private var useCards
  @Default(.glassEnabled) private var glass
  @Environment(\.accessibilityReduceTransparency) private var reduced

  var body: some View {
    ZStack {
      if !glass || reduced {
        Color(nsColor: .windowBackgroundColor)
      } else {
        GlassEffectView()
      }

      Group {
        if useCards {
          CardPanel(searchFocused: $searchFocused, query: $appState.history.searchQuery)
            .background {
              // The system can choose a solid material. Keep the cards
              // visually distinct even with Reduce Transparency enabled.
              LinearGradient(colors: [Color.accentColor.opacity(0.10), Color.primary.opacity(0.065)],
                             startPoint: .topLeading, endPoint: .bottomTrailing)
              .allowsHitTesting(false)
            }
        } else {
          classicPanel
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .animation(.easeInOut(duration: 0.2), value: !useCards && appState.searchVisible)
    .environment(appState)
    .environment(modifierFlags)
    .environment(\.scenePhase, scenePhase)
    .onChange(of: appState.isEditingItem) { _, isEditingItem in
      // A sheet's text controls otherwise remain the logical focus target after
      // dismissal, preventing the popup's key handler from receiving shortcuts.
      searchFocused = !isEditingItem && (!useCards || appState.searchExpanded)
    }
    .onChange(of: appState.searchExpanded) {
      if !useCards || !appState.searchExpanded { searchFocused = !useCards }
    }
    // FloatingPanel is not a scene, so let's implement custom scenePhase..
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
  private var classicPanel: some View {
    VStack(spacing: 0) {
      SlideoutView(controller: appState.preview) {
        HeaderView(
          controller: appState.preview,
          searchFocused: $searchFocused
        )
        VStack(alignment: .leading, spacing: 0) {
          HistoryListView(
            searchQuery: $appState.history.searchQuery,
            searchFocused: $searchFocused
          )
          FooterView(footer: appState.footer)
        }
        .animation(.default.speed(3), value: appState.history.items)
        .padding(.horizontal, Popup.horizontalPadding)
        .onAppear {
          searchFocused = true
        }
        .onMouseMove {
          appState.navigator.isKeyboardNavigating = false
        }
      } slideout: {
        SlideoutContentView()
      }
      .frame(minHeight: 0)
      .layoutPriority(1)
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
