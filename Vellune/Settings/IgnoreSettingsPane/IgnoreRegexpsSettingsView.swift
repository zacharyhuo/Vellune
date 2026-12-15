import Defaults
import SwiftUI

struct IgnoreRegexpsSettingsView: View {
  @Default(.ignoreRegexp) private var expressions

  var body: some View {
    IgnoreRuleList(rules: $expressions, regularExpressions: true)
  }
}

/// Keep the last saved exclusion active while editing. Invalid or duplicate
/// expressions cannot silently replace a working privacy rule.
struct IgnoreRuleList: View {
  @Binding var rules: [String]
  let regularExpressions: Bool
  @State private var selection: String?
  @State private var editing = false
  @State private var original: String?
  @State private var draft = ""
  @FocusState private var focused: Bool

  private var invalid: Bool {
    regularExpressions && !draft.isEmpty && (try? NSRegularExpression(pattern: draft)) == nil
  }

  private var duplicate: Bool { original != draft && rules.contains(draft) }

  var body: some View {
    VStack(alignment: .leading) {
      List(rules, id: \.self, selection: $selection) { rule in
        Text(verbatim: rule)
          .font(.system(.body, design: .monospaced))
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
          .onTapGesture(count: 2) { edit(rule) }
          .tag(rule)
      }
      .onDeleteCommand { remove() }

      HStack {
        ControlGroup {
          Button { edit(nil) } label: { Label("Add rule", systemImage: "plus") }
          Button(action: remove) { Label("Remove rule", systemImage: "minus") }
            .disabled(selection == nil)
          Button { edit(selection) } label: { Label("Edit rule", systemImage: "pencil") }
            .disabled(selection == nil)
        }
        .labelStyle(.iconOnly)
        .fixedSize()
        Spacer()
        if !regularExpressions {
          Button {
            selection = nil
            Defaults.reset(.ignoredPasteboardTypes)
          } label: {
            Text("IgnoredPasteboardTypesReset", tableName: "IgnoreSettings")
          }
        }
      }

      Text(regularExpressions ? "IgnoredRegexpsDescription" : "IgnoredPasteboardTypesDescription",
           tableName: "IgnoreSettings")
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.secondary)
        .controlSize(.small)
    }
    .padding()
    .sheet(isPresented: $editing) {
      VStack(alignment: .leading, spacing: 12) {
        Text(regularExpressions ? "Regular expression" : "Pasteboard type").font(.headline)
        TextField(regularExpressions ? "Pattern" : "Type identifier", text: $draft)
          .font(.system(.body, design: .monospaced))
          .disableAutocorrection(true)
          .focused($focused)
        if invalid || duplicate {
          Label(invalid ? "Invalid regular expression" : "This rule already exists", systemImage: "exclamationmark.triangle")
            .foregroundStyle(.orange)
        }
        HStack {
          Spacer()
          Button("Cancel") { editing = false }.keyboardShortcut(.cancelAction)
          Button("Save") { save() }
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || invalid || duplicate)
            .keyboardShortcut(.defaultAction)
        }
      }
      .onAppear { focused = true }
      .padding(20)
      .frame(width: 380)
    }
  }

  private func edit(_ rule: String?) {
    original = rule
    draft = rule ?? ""
    editing = true
  }

  private func save() {
    if let original, let index = rules.firstIndex(of: original) {
      rules[index] = draft
    } else {
      rules.append(draft)
    }
    selection = draft
    editing = false
  }

  private func remove() {
    guard let selection else { return }
    rules.removeAll { $0 == selection }
    self.selection = nil
  }
}
