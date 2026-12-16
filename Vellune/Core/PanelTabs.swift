import Foundation

/// A tab is a saved filter over existing records. Store bundle IDs only, never
/// history, application paths, security-scoped bookmarks or copies of icons.
nonisolated struct AppTab: Codable, Identifiable, Hashable, Sendable {
  let id: UUID
  let name: String
  private let sources: [String: String]

  var applications: [String] { sources.values.sorted() }

  init?(id: UUID = UUID(), name: String, applications: [String]) {
    let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
    var sources: [String: String] = [:]
    for app in applications {
      let value = app.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let key = CapturePolicy.identifier(value), sources[key] == nil else { continue }
      sources[key] = value
    }
    guard !title.isEmpty, !sources.isEmpty else { return nil }
    self.id = id
    self.name = title
    self.sources = sources
  }

  func includes(_ source: String?) -> Bool {
    guard let key = CapturePolicy.identifier(source) else { return false }
    return sources[key] != nil
  }
}

nonisolated enum ClipCategory: Codable, Hashable, Identifiable, Sendable {
  case all, text, links, images, files, pinned
  case applications(AppTab)

  var id: String {
    switch self {
    case .all: "all"
    case .text: "text"
    case .links: "links"
    case .images: "images"
    case .files: "files"
    case .pinned: "pinned"
    case .applications(let tab): tab.id.uuidString
    }
  }

  func matches(_ kind: @autoclosure () -> ClipKind, pinned: Bool, source: String? = nil) -> Bool {
    switch self {
    case .all: true
    case .text: [.text, .color].contains(kind())
    case .links: kind() == .link
    case .images: kind() == .image
    case .files: kind() == .file
    case .pinned: pinned
    case .applications(let tab): tab.includes(source)
    }
  }
}

nonisolated struct PanelTabs: Equatable, Codable, Sendable {
  // All is always first and reachable, even when every other tab is hidden.
  private(set) var entries: [ClipCategory] = [.text, .links, .images, .files, .pinned]
  private var hidden: Set<String> = []

  var visible: [ClipCategory] { [.all] + entries.filter { !hidden.contains($0.id) } }

  func neighbor(of category: ClipCategory, step: Int) -> ClipCategory {
    let tabs = visible
    guard let index = tabs.firstIndex(of: category) else { return .all }
    return tabs[(index + (step % tabs.count) + tabs.count) % tabs.count]
  }

  mutating func setVisible(_ visible: Bool, for category: ClipCategory) {
    guard entries.contains(category) else { return }
    if visible { hidden.remove(category.id) } else { hidden.insert(category.id) }
  }

  mutating func move(_ category: ClipCategory, by step: Int) {
    guard let index = entries.firstIndex(of: category), entries.indices.contains(index + step) else { return }
    entries.insert(entries.remove(at: index), at: index + step)
  }

  func canSave(_ tab: AppTab) -> Bool {
    !entries.contains {
      guard case let .applications(other) = $0, other.id != tab.id else { return false }
      return tab.name.localizedCaseInsensitiveCompare(other.name) == .orderedSame
    }
  }

  @discardableResult
  mutating func save(_ tab: AppTab) -> Bool {
    guard canSave(tab) else { return false }
    let category = ClipCategory.applications(tab)
    if let index = entries.firstIndex(where: { $0.id == category.id }) {
      entries[index] = category
    } else {
      entries.append(category)
    }
    return true
  }

  mutating func remove(_ tab: AppTab) {
    let id = tab.id.uuidString
    entries.removeAll { $0.id == id }
    hidden.remove(id)
  }
}
