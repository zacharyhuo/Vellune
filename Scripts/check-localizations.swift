// Run from the repository root using swift Scripts/check-localizations.swift.
import Foundation

let files = FileManager.default
let root = URL(fileURLWithPath: "Vellune", isDirectory: true)
let sourceFiles = files.enumerator(at: root, includingPropertiesForKeys: nil)!
let format = try NSRegularExpression(pattern: #"%(?:[0-9]+\$)?(?:ll|l|z)?[diuoxXfFeEgGaAcCsSp@%]"#)

func table(_ url: URL) throws -> [String: String] {
  let data = try Data(contentsOf: url)
  let result = try PropertyListSerialization.propertyList(from: data, format: nil)
  guard let entries = result as? [String: String] else {
    fatalError("Expected a string table in \(url.path)")
  }
  return entries
}

func arguments(_ string: String) -> [String] {
  let text = string as NSString
  let matches = format.matches(in: string, range: NSRange(location: 0, length: text.length))
  return matches.map { text.substring(with: $0.range) }.filter { $0 != "%%" }
}

var checkedTables = 0
var checkedKeys = 0
for case let file as URL in sourceFiles where file.pathExtension == "strings" {
  let entries = try table(file)
  checkedTables += 1
  let locale = file.deletingLastPathComponent()
  guard locale.lastPathComponent == "en.lproj" else { continue }
  let chinese = locale.deletingLastPathComponent()
    .appendingPathComponent("zh-Hans.lproj").appendingPathComponent(file.lastPathComponent)
  let translations = try table(chinese)
  for (key, value) in entries {
    guard let text = translations[key], !text.isEmpty, arguments(text) == arguments(value) else {
      fatalError("Missing or incompatible translation of \(key) in \(chinese.path)")
    }
    checkedKeys += 1
  }
}
guard checkedTables > 0, checkedKeys > 0 else { fatalError("No string tables found") }
print("Read \(checkedTables) string tables. Verified \(checkedKeys) Simplified Chinese translations and their format arguments.")
