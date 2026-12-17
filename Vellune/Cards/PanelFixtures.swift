#if DEBUG
import AppKit
import Defaults

// Only reachable with the isolated, in-memory UI test suite. Screenshots and
// UI tests must never depend on what was on the host's real clipboard.
enum PanelFixtures {
  static var placement: PanelPlacement? {
    guard AppDelegate.isTesting,
          let option = CommandLine.arguments.first(where: { $0.hasPrefix("cards-fixture=") }) else { return nil }
    guard let position = PanelPosition(rawValue: String(option.dropFirst("cards-fixture=".count))) else { return nil }
    let layout: PanelLayout = CommandLine.arguments.contains("vertical-cards") ? .vertical : .horizontal
    return PanelPlacement(layout: layout, position: position)
  }

  static func configure() {
    guard let placement else { return }
    if CommandLine.arguments.contains("dark-cards") {
      NSApp.appearance = NSAppearance(named: .darkAqua)
    } else {
      NSApp.appearance = NSAppearance(named: .aqua)
    }
    if CommandLine.arguments.contains("many-tabs") {
      var tabs = PanelTabs()
      for title in ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "Development", "文档", "设计"] {
        if let tab = AppTab(name: title, applications: ["com.apple.Safari"]) {
          tabs.save(tab)
        }
      }
      Defaults[.panelTabs] = tabs
    }
    Defaults[.panelLayout] = placement.layout
    Defaults[placement.layout.positionPreference] = placement.position
    Defaults[.glassEnabled] = !CommandLine.arguments.contains("solid-cards")
    Defaults[.batchEnabled] = CommandLine.arguments.contains("batch-cards")
    if CommandLine.arguments.contains("auto-inspector") {
      Defaults[.previewCards] = true
      Defaults[.previewDelay] = 250
    }
    if CommandLine.arguments.contains("compact-cards") {
      Defaults[placement.sizePreference] = placement.minimumSize
    }
  }

  static func present(in panel: FloatingPanel) {
    guard placement != nil else { return }
    if let data = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath).tiffRepresentation {
      let image = HistoryItem()
      Storage.shared.context.insert(image)
      image.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.tiff.rawValue, value: data)]
      image.firstCopiedAt = .now - 4_000
      image.lastCopiedAt = image.firstCopiedAt
      image.application = "com.apple.Preview"
      image.title = "Vellune"
      History.shared.add(image)
    }
    let chinese = CommandLine.arguments.contains("zh_CN")
    let note = chinese
      ? "观月笔记\n\n蓝调时刻从 18:40 开始。带上便携三脚架和 50 mm 镜头。"
      : "Observing the moon\n\nBlue hour begins at 18:40. Bring the small tripod and a 50 mm lens."
    // Vary the case so two distinct history items render the same swatch.
    let terminal = CommandLine.arguments.contains("paired-swatches") ? "#248b81" : "swift test --filter PanelGeometry"
    let samples: [(String, String, TimeInterval)] = [
      ("com.apple.TextEdit", chinese ? "九月，在湖边等月升。" : "September, waiting by the lake for moonrise.", 3820),
      ("com.apple.finder", "file:///Users/Shared/Field%20notes.pdf", 2840),
      ("com.apple.Terminal", terminal, 1640),
      ("com.apple.TextEdit", chinese ? "往西望去，弯月就在地平线上方。" : "Locate the crescent just above the western horizon.", 840),
      ("com.apple.Safari", "https://developer.apple.com/design/human-interface-guidelines/", 490),
      ("com.apple.Preview", "#248B81", 156),
      ("com.apple.Notes", note, 24)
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
    panel.open()
  }
}
#endif
