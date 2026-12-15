import Foundation

/// Treat a declared source as another signal, never as permission to bypass the
/// foreground app check. A pasteboard producer controls the source type.
nonisolated struct CapturePolicy: Sendable {
  let applications: Set<String>
  let allowList: Bool

  init(applications: Set<String>, allowList: Bool) {
    self.applications = Set(applications.compactMap(Self.identifier))
    self.allowList = allowList
  }

  // Bundle identifiers are case-insensitive. Normalize a producer-supplied
  // identifier the same way as one read from an application bundle.
  private static func identifier(_ raw: String?) -> String? {
    guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
    return value.lowercased()
  }

  /// Keep the order and original case that Settings shows. In allowlist mode
  /// opting out means removing the app from the list of allowed sources.
  static func excluding(_ source: String, from entries: [String], allowList: Bool) -> [String] {
    guard let id = identifier(source) else { return entries }
    if allowList { return entries.filter { identifier($0) != id } }
    if entries.contains(where: { identifier($0) == id }) { return entries }
    return entries + [source.trimmingCharacters(in: .whitespacesAndNewlines)]
  }

  func permits(foreground: String?, declared: String?) -> Bool {
    let front = Self.identifier(foreground)
    let source = Self.identifier(declared)
    if allowList {
      guard let front, applications.contains(front) else { return false }
      return source.map(applications.contains) ?? true
    }
    return !(front.map(applications.contains) ?? false) && !(source.map(applications.contains) ?? false)
  }
}

nonisolated struct ClipboardDeadline: Equatable, Sendable {
  let changeCount: Int
  let expires: Date

  static func customSeconds(_ input: String) -> Int? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let seconds = Int32(text), seconds > 0 else { return nil }
    return Int(seconds)
  }

  init?(changeCount: Int, copiedAt: Date, interval: Int) {
    guard interval > 0 else { return nil }
    self.changeCount = changeCount
    expires = copiedAt.addingTimeInterval(TimeInterval(interval))
  }

  func shouldClear(at date: Date, currentCount: Int) -> Bool {
    currentCount == changeCount && date >= expires
  }

  static func expired(lastCopy: Date, pinned: Bool, interval: Int, now: Date) -> Bool {
    !pinned && interval > 0 && now.timeIntervalSince(lastCopy) >= Double(interval)
  }
}

nonisolated enum ClipKind: String, Sendable {
  case text, link, color, image, file

  /// Classify from the pasteboard type names and a bounded title. Looking at
  /// image bytes or loading a URL here makes scrolling and filtering expensive.
  static func classify(hasFiles: Bool, hasImage: Bool, text: String) -> ClipKind {
    if hasFiles { return .file }
    if hasImage { return .image }
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.first == "#", [4, 5, 7, 9].contains(value.utf8.count),
       value.dropFirst().allSatisfy(\.isHexDigit) {
      return .color
    }
    if value.prefix(8).lowercased().hasPrefix("http"),
       !value.contains(where: \.isWhitespace),
       let url = URL(string: value),
       let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
       let host = url.host, !host.isEmpty {
      return .link
    }
    return .text
  }
}

nonisolated enum ClipCategory: String, Sendable, CaseIterable {
  case all, text, links, images, files, pinned

  func matches(_ kind: ClipKind, pinned: Bool) -> Bool {
    switch self {
    case .all: true
    case .text: kind == .text || kind == .color
    case .links: kind == .link
    case .images: kind == .image
    case .files: kind == .file
    case .pinned: pinned
    }
  }
}

nonisolated enum BatchSeparator: String, CaseIterable, Sendable {
  case newline, space, tab, none

  var text: String {
    switch self {
    case .newline: "\n"
    case .space: " "
    case .tab: "\t"
    case .none: ""
    }
  }

  func join(_ values: [String]) -> String { values.joined(separator: text) }
}

nonisolated enum TypingPlan {
  // CGEvent accepts a limited UTF-16 payload. Do not split an emoji, a combining
  // sequence or a surrogate pair, and never synthesize control key presses.
  static let maxUnitsPerEvent = 20
  static let maxCharacters = 4_096

  static func chunks(for text: String) -> [[UInt16]]? {
    guard !text.isEmpty, text.utf8.count <= maxUnitsPerEvent * maxCharacters * 4 else { return nil }
    var chunks: [[UInt16]] = []
    for character in text {
      guard chunks.count < maxCharacters,
            !character.unicodeScalars.contains(where: {
              CharacterSet.controlCharacters.contains($0) && $0.value != 0x200D
                && ![9, 10, 13].contains($0.value)
            }) else { return nil }
      let units = Array(String(character).utf16)
      guard units.count <= maxUnitsPerEvent else { return nil }
      chunks.append(units)
    }
    return chunks
  }
}
