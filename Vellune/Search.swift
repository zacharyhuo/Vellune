import AppKit
import Defaults
import Fuse

struct Search {
  enum Mode: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
    case exact
    case fuzzy
    case regexp
    case mixed

    var id: Self { self }

    var description: String {
      switch self {
      case .exact:
        return NSLocalizedString("Exact", tableName: "GeneralSettings", comment: "")
      case .fuzzy:
        return NSLocalizedString("Fuzzy", tableName: "GeneralSettings", comment: "")
      case .regexp:
        return NSLocalizedString("Regex", tableName: "GeneralSettings", comment: "")
      case .mixed:
        return NSLocalizedString("Mixed", tableName: "GeneralSettings", comment: "")
      }
    }
  }

  struct SearchResult: Equatable {
    var score: Double?
    var object: HistoryItemDecorator
    var ranges: [Range<String.Index>] = []
  }

  private let fuse = Fuse(threshold: 0.7)
  // Bound work on long titles while keeping the character at offset 5,000 searchable.
  private let fuzzySearchLimit = 5_001

  func search(string: String, within items: [HistoryItemDecorator]) -> [SearchResult] {
    guard !string.isEmpty else { return items.map { SearchResult(object: $0) } }

    func matches(_ options: String.CompareOptions) -> [SearchResult] {
      items.compactMap { item in
        guard let range = item.title.range(of: string, options: options) else { return nil }
        return SearchResult(object: item, ranges: [range])
      }
    }

    switch Defaults[.searchMode] {
    case .exact:
      return matches(.caseInsensitive)
    case .regexp:
      return matches(.regularExpression)
    case .fuzzy:
      return fuzzySearch(string, within: items)
    case .mixed:
      let exact = matches(.caseInsensitive)
      if !exact.isEmpty { return exact }
      let regex = matches(.regularExpression)
      return regex.isEmpty ? fuzzySearch(string, within: items) : regex
    }
  }

  private func fuzzySearch(_ query: String, within items: [HistoryItemDecorator]) -> [SearchResult] {
    let pattern = fuse.createPattern(from: query)
    let matches: [SearchResult] = items.compactMap { item in
      let title = String(item.title.prefix(fuzzySearchLimit))
      guard let match = fuse.search(pattern, in: title) else { return nil }
      let ranges = match.ranges.map { range in
        let start = title.index(title.startIndex, offsetBy: range.lowerBound)
        let end = title.index(title.startIndex, offsetBy: range.upperBound + 1)
        return start..<end
      }
      return SearchResult(score: match.score, object: item, ranges: ranges)
    }
    return matches.sorted { ($0.score ?? 0) < ($1.score ?? 0) }
  }
}
