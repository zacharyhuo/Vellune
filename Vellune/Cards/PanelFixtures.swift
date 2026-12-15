#if DEBUG
import AppKit
import Defaults

// Only reachable with the isolated, in-memory UI test suite. Screenshots and
// UI tests must never depend on what was on the host's real clipboard.
enum PanelFixtures {
  static var placement: PanelPlacement? {
    guard AppDelegate.isTesting,
          let option = CommandLine.arguments.first(where: { $0.hasPrefix("cards-fixture=") }) else { return nil }
    return PanelPlacement(rawValue: String(option.dropFirst("cards-fixture=".count)))
  }

  static func configure() {
    guard let placement else { return }
    if CommandLine.arguments.contains("dark-cards") {
      NSApp.appearance = NSAppearance(named: .darkAqua)
    } else {
      NSApp.appearance = NSAppearance(named: .aqua)
    }
    Defaults[.useCards] = true
    Defaults[.placement] = placement
    Defaults[.glassEnabled] = !CommandLine.arguments.contains("solid-cards")
    Defaults[.batchEnabled] = true
    Defaults[.showSpecialSymbols] = false
    if CommandLine.arguments.contains("compact-cards") {
      Defaults[placement.sizePreference] = placement.minimumSize
    }
  }

  static func present(in panel: FloatingPanel<ContentView>) {
    guard placement != nil else { return }
    let samples: [(String, String, TimeInterval)] = [
      ("com.apple.TextEdit", "The moon is a friend for the lonesome to talk to.", 3820),
      ("com.apple.finder", "file:///Users/Shared/Field%20notes.pdf", 2840),
      ("com.apple.Terminal", "swift test --filter PanelGeometry", 1640),
      ("com.apple.TextEdit", "Locate the crescent just above the western horizon.", 840),
      ("com.apple.Safari", "https://developer.apple.com/design/human-interface-guidelines/", 490),
      ("com.apple.Preview", "#248B81", 156),
      ("com.apple.Notes", "Observing the moon\n\nBlue hour begins at 18:40. Bring the small tripod and a 50 mm lens.", 24)
    ]
    for (application, text, age) in samples {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = [HistoryItemContent(type: text.hasPrefix("file:") ? "public.file-url" : "public.utf8-plain-text",
                                          value: Data(text.utf8))]
      item.firstCopiedAt = .now - age
      item.lastCopiedAt = item.firstCopiedAt
      item.application = application
      item.title = item.generateTitle()
      History.shared.add(item)
    }
    panel.open(height: 320)
  }
}
#endif
