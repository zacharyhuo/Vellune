import Foundation

/// Read text without creating a WebKit document. Importing arbitrary HTML as
/// an attributed string may load external resources, even for a hidden title.
/// The original representation is left intact for an explicit paste.
nonisolated enum HTMLPreview {
  static func text(_ data: Data) -> String? {
    // Bound the parser's working set for HTML-only copies. Most applications
    // also provide plain text, which always has priority.
    guard !data.isEmpty, data.count <= 4 * 1024 * 1024 else { return nil }
    if !data.contains(0x3c) { return String(data: data, encoding: .utf8) }
    guard let document = try? XMLDocument(data: data,
                                           options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever]),
          let root = document.rootElement() else { return nil }
    var text = ""
    append(root, to: &text)
    return text.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func append(_ node: XMLNode, to text: inout String) {
    if node.kind == .text {
      if let value = node.stringValue { text += value }
      return
    }
    guard node.kind == .element else { return }
    let name = node.name?.lowercased()
    switch name {
    case "head", "style", "script", "noscript", "template", "iframe", "object", "svg":
      return
    case "br":
      text += "\n"
      return
    default:
      for child in node.children ?? [] { append(child, to: &text) }
    }
    switch name {
    case "p", "div", "li", "tr", "h1", "h2", "h3", "h4", "h5", "h6", "pre":
      if !text.isEmpty && !text.hasSuffix("\n") { text += "\n" }
    default:
      break
    }
  }
}
