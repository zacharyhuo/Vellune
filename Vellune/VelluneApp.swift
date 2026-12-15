import SwiftUI

@main
struct VelluneApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

  // SwiftUI needs a scene. AppDelegate owns the visible status item.
  @State private var hiddenMenu: Bool = false

  var body: some Scene {
    MenuBarExtra("", isInserted: $hiddenMenu) {
      EmptyView()
    }
  }
}
