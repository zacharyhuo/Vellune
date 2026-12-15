import Foundation
import Testing
@testable import VelluneCore

@Test func excludedAppsWin() {
  let filter = CapturePolicy(applications: ["private"], allowList: false)
  #expect(!filter.permits(foreground: "private", declared: "safe"))
  #expect(!filter.permits(foreground: "safe", declared: "private"))
  #expect(filter.permits(foreground: "notes", declared: nil))
  #expect(!filter.permits(foreground: "notes", declared: "PRIVATE \n"))
  #expect(!filter.permits(foreground: "Private", declared: nil))
  #expect(filter.permits(foreground: nil, declared: nil))
  let whitelist = CapturePolicy(applications: ["notes"], allowList: true)
  #expect(!whitelist.permits(foreground: nil, declared: "notes"))
  #expect(!whitelist.permits(foreground: "notes", declared: "private"))
  #expect(!whitelist.permits(foreground: "private", declared: "notes"))
  #expect(whitelist.permits(foreground: "notes", declared: nil))
  #expect(whitelist.permits(foreground: "NOTES", declared: "Notes"))
  #expect(!whitelist.permits(foreground: " \n", declared: "notes"))
  #expect(whitelist.permits(foreground: "notes", declared: "notes"))
}

@Test func excludingFromACardRespectsBothAppListModes() {
  let apps = ["com.example.First", "com.example.Second"]
  let third = "com.example.Third"
  let extended = CapturePolicy.excluding(third, from: apps, allowList: false)
  #expect(extended == apps + [third])
  #expect(CapturePolicy.excluding(third.uppercased(), from: extended, allowList: false) == extended)
  #expect(CapturePolicy.excluding(" ", from: apps, allowList: false) == apps)
  let allowed = CapturePolicy.excluding(third.lowercased(), from: extended, allowList: true)
  #expect(allowed == apps)
  let policy = CapturePolicy(applications: Set(allowed), allowList: true)
  #expect(!policy.permits(foreground: third, declared: nil))
  #expect(policy.permits(foreground: apps[0], declared: nil))
}

@Test func pasteboardAndHistoryExpiryAreIndependent() throws {
  let now = Date(timeIntervalSince1970: 100)
  #expect(ClipboardDeadline(changeCount: 1, copiedAt: now, interval: 0) == nil)
  #expect(ClipboardDeadline(changeCount: 1, copiedAt: now, interval: -5) == nil)
  let expiration = try #require(ClipboardDeadline(changeCount: 8, copiedAt: now, interval: 10))
  #expect(!expiration.shouldClear(at: now, currentCount: 8))
  #expect(expiration.shouldClear(at: now + 10, currentCount: 8))
  #expect(!expiration.shouldClear(at: now + 60, currentCount: 9))
  #expect(!ClipboardDeadline.expired(lastCopy: now, pinned: true, interval: 5, now: now + 100))
  #expect(!ClipboardDeadline.expired(lastCopy: now, pinned: false, interval: 0, now: now + 100))
  #expect(!ClipboardDeadline.expired(lastCopy: now, pinned: false, interval: 10, now: now + 9))
  #expect(ClipboardDeadline.expired(lastCopy: now, pinned: false, interval: 10, now: now + 10))
}

@Test func customClearingDelayRequiresWholePositiveSeconds() {
  #expect(ClipboardDeadline.customSeconds(" 45 ") == 45)
  #expect(ClipboardDeadline.customSeconds("1") == 1)
  #expect(ClipboardDeadline.customSeconds("43200") == 43_200)
  for value in ["", "0", "15 seconds", "2.5", "-1", "2147483648", String(repeating: "1", count: 512)] {
    #expect(ClipboardDeadline.customSeconds(value) == nil)
  }
}

@Test func filterKinds() {
  func classify(_ value: String) -> ClipKind {
    ClipKind.classify(hasFiles: false, hasImage: false, text: value)
  }
  #expect(classify("  hTTps://example.org/docs?a=3 \n") == .link)
  #expect(classify("http://") == .text)
  #expect(classify("http://a.b other") == .text)
  #expect(classify("javascript:confirm()") == .text)
  #expect(classify("https://测试.中国/文档") == .link)
  #expect(classify("#234") == .color)
  #expect(classify("#ab1782ff") == .color)
  #expect(classify("#12") == .text)
  #expect(classify("#xyz") == .text)
  #expect(ClipKind.classify(hasFiles: true, hasImage: true, text: "#fff") == .file)
  #expect(ClipKind.classify(hasFiles: false, hasImage: true, text: "OCR") == .image)
  for kind in [ClipKind.text, .link, .color, .image, .file] {
    #expect(ClipCategory.all.matches(kind, pinned: false))
    #expect(ClipCategory.pinned.matches(kind, pinned: true))
    #expect(!ClipCategory.pinned.matches(kind, pinned: false))
    #expect(ClipCategory.allCases.filter { $0.matches(kind, pinned: false) }.count == 2)
  }
}

@Test func batchKeepsOrderAndWhitespace() {
  let values = ["z ", "a\n", "字"]
  #expect(BatchSeparator.newline.join(values) == "z \na\n\n字")
  #expect(BatchSeparator.tab.join(values) == "z \ta\n\t字")
  #expect(BatchSeparator.space.join(values) == "z  a\n 字")
  #expect(BatchSeparator.none.join(values) == "z a\n字")
}

@Test func syntheticTypingIsBoundedAndUnicodeSafe() throws {
  let value = "👨‍👩‍👦e\u{301}🇨🇳例\n🫶🏽"
  let chunks = try #require(TypingPlan.chunks(for: value))
  #expect(chunks.count == value.count)
  #expect(chunks.flatMap { $0 } == Array(value.utf16))
  #expect(TypingPlan.chunks(for: "") == nil)
  #expect(TypingPlan.chunks(for: "escape\u{1B}") == nil)
  #expect(TypingPlan.chunks(for: String(repeating: "A", count: 4097)) == nil)
  #expect(TypingPlan.chunks(for: "e" + String(repeating: "\u{301}", count: 30)) == nil)
}
