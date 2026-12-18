import AppKit
import Testing
import Defaults
@testable import Vellune

extension SharedStateTests {
  @MainActor
  final class HistoryItemDecoratorTests {
    let savedHighlightMatch = Defaults[.highlightMatch]

    init() {
      Defaults[.highlightMatch] = .bold
    }

    deinit {
      Defaults[.highlightMatch] = savedHighlightMatch
    }

    @Test("String")
    func string() {
      let title = "foo"
      let itemDecorator = HistoryItemDecorator(historyItem(title))
      #expect(itemDecorator.title == title)
      #expect(!itemDecorator.hasImage)
    }

    @Test("Edited and recognized titles are read directly from the history item")
    func titleTracksModel() {
      let decorated = HistoryItemDecorator(historyItem("original"))
      decorated.item.title = "updated"
      #expect(decorated.title == "updated")
    }

    @Test("RTF")
    func rtf() {
      let rtf = NSAttributedString(string: "foo").rtf(
        from: NSRange(0...2),
        documentAttributes: [:]
      )
      let itemDecorator = HistoryItemDecorator(historyItem(rtf, .rtf))
      #expect(itemDecorator.title == "foo")
      #expect(!itemDecorator.hasImage)
    }

    @Test("HTML")
    func html() {
      let html = "<a href='#'>foo</a>".data(using: .utf8)
      let itemDecorator = HistoryItemDecorator(historyItem(html, .html))
      #expect(itemDecorator.title == "foo")
      #expect(!itemDecorator.hasImage)
    }

    @Test("Cards identify image content before rendering a preview")
    func image() async throws {
      let image = try #require(NSImage(named: "VelluneMenu"))
      #expect(image.isTemplate)
      let itemDecorator = HistoryItemDecorator(historyItem(image))
      #expect(itemDecorator.hasImage)
      #expect(itemDecorator.title == "")
      #expect(itemDecorator.imageDetails == nil)
      let data = try #require(itemDecorator.item.imageData)
      let decoded = await ClipboardImage.decode(data, maxPixelSize: 640)
      let preview = try #require(decoded)
      #expect(preview.details.bytes == data.count)
      #expect(preview.details.width == preview.bitmap.width)
      #expect(preview.details.height == preview.bitmap.height)
    }

    @Test("The inspector and card decode within their respective pixel budgets")
    func boundedImage() async throws {
      let image = NSImage(size: NSSize(width: 1200, height: 600), flipped: false) { bounds in
        NSColor.systemBlue.setFill()
        bounds.fill()
        return true
      }
      let data = try #require(image.tiffRepresentation)
      for limit in [640, 1536] {
        let decoded = await ClipboardImage.decode(data, maxPixelSize: limit)
        let preview = try #require(decoded)
        #expect(preview.bitmap.width <= limit)
        #expect(preview.bitmap.width == 2 * preview.bitmap.height)
        #expect(preview.details.width >= 1200)
        #expect(preview.details.height >= 600)
      }
      let missing = await ClipboardImage.decode(Data(), maxPixelSize: 640)
      #expect(missing == nil)
    }

    @Test("File", arguments: ["/tmp/foo.bar", "/tmp/产品培训/产品培训.txt"])
    func file(path: String) {
      let url = URL(filePath: path)
      let itemDecorator = HistoryItemDecorator(historyItem(url))
      #expect(itemDecorator.title == "file://\(path)")
      #expect(!itemDecorator.hasImage)
    }

    @Test("Item without data")
    func itemWithoutData() {
      let itemDecorator = HistoryItemDecorator(historyItem(nil))
      #expect(itemDecorator.title == "")
      #expect(!itemDecorator.hasImage)
    }

    @Test("Unpinned by default")
    func unpinnedByDefault() {
      let itemDecorator = HistoryItemDecorator(historyItem("foo"))
      #expect(itemDecorator.item.pin == nil)
      #expect(!itemDecorator.isPinned)
    }

    @Test("Deallocates when no longer referenced")
    func deallocatesWhenNoLongerReferenced() {
      weak var weakDecorator: HistoryItemDecorator?

      autoreleasepool {
        let itemDecorator = HistoryItemDecorator(historyItem("foo"))
        weakDecorator = itemDecorator
        #expect(weakDecorator != nil)
      }

      #expect(weakDecorator == nil)
    }

    @Test("Highlight")
    func highlight() throws {
      let itemDecorator = HistoryItemDecorator(historyItem("foo bar baz"))
      itemDecorator.highlight("random", [
        range(from: 1, to: 2, in: itemDecorator),
        range(from: 8, to: 10, in: itemDecorator)
      ])
      var expectedTitle = AttributedString("foo bar baz")
      expectedTitle[try #require(expectedTitle.range(of: "oo"))].inlinePresentationIntent = .stronglyEmphasized
      expectedTitle[try #require(expectedTitle.range(of: "baz"))].inlinePresentationIntent = .stronglyEmphasized
      #expect(itemDecorator.attributedTitle == expectedTitle)
      itemDecorator.highlight("", [])
      #expect(itemDecorator.attributedTitle == nil)
    }

    @Test("Italic matches inherit the card font, including multi-scalar characters")
    func italicHighlight() throws {
      Defaults[.highlightMatch] = .italic
      let item = HistoryItemDecorator(historyItem("月🌙色"))
      item.highlight("🌙", [range(from: 1, to: 1, in: item)])
      var expected = AttributedString("月🌙色")
      expected[try #require(expected.range(of: "🌙"))].inlinePresentationIntent = .emphasized
      #expect(item.attributedTitle == expected)
    }

    // swiftlint:disable:next identifier_name
    private func range(from: Int, to: Int, in item: HistoryItemDecorator) -> Range<String.Index> {
      let startIndex = item.title.startIndex
      let lowerBound = item.title.index(startIndex, offsetBy: from)
      let upperBound = item.title.index(startIndex, offsetBy: to + 1)

      return lowerBound..<upperBound
    }
  }
}
