import Defaults
import SwiftUI

struct TabSettingsView: View {
  @Environment(\.dismiss) private var dismiss
  @Default(.panelTabs) private var tabs
  @State private var editing = false
  @State private var editID = UUID()
  @State private var name = ""
  @State private var applications: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if editing {
        editor
      } else {
        overview
      }
    }
    .padding(20)
    .frame(width: 560, height: 458)
  }

  @ViewBuilder private var overview: some View {
    Text("Manage tabs").font(.title2.weight(.semibold))
    Text("Choose which tabs to show and change their order. All stays first.")
      .foregroundStyle(.secondary)
    List {
      ForEach(tabs.entries) { category in
        HStack(spacing: 10) {
          Toggle(isOn: Binding(
            get: { tabs.visible.contains(category) },
            set: { tabs.setVisible($0, for: category) }
          )) {
            Label {
              Text(verbatim: category.title).lineLimit(1)
            } icon: {
              Image(systemName: category.symbol)
            }
          }
          .toggleStyle(.checkbox)
          Spacer()
          if case .applications(let tab) = category {
            Button("Edit…") { edit(tab) }
              .accessibilityIdentifier("edit-tab")
            Button {
              tabs.remove(tab)
            } label: {
              Image(systemName: "minus.circle")
            }
            .help(Text("Remove tab"))
            .accessibilityLabel(Text("Remove tab"))
            .accessibilityIdentifier("remove-tab")
          }
          Button {
            tabs.move(category, by: -1)
          } label: {
            Image(systemName: "chevron.up")
          }
          .disabled(category == tabs.entries.first)
          .accessibilityLabel(Text("Move tab earlier"))
          .help(Text("Move tab earlier"))
          Button {
            tabs.move(category, by: 1)
          } label: {
            Image(systemName: "chevron.down")
          }
          .disabled(category == tabs.entries.last)
          .accessibilityLabel(Text("Move tab later"))
          .help(Text("Move tab later"))
        }
        .buttonStyle(.borderless)
        .frame(height: 32)
      }
    }
    .listStyle(.inset)
    HStack {
      Button("Add tab", systemImage: "plus") { edit(nil) }
        .accessibilityIdentifier("add-tab")
      Spacer()
      Button("Done") { dismiss() }
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("finish-tabs")
    }
  }

  private func edit(_ existing: AppTab?) {
    editID = existing?.id ?? UUID()
    name = existing?.name ?? ""
    applications = existing?.applications ?? []
    editing = true
  }

  private var draft: AppTab? {
    AppTab(id: editID, name: name, applications: applications)
  }

  private var duplicate: Bool {
    guard let draft else { return false }
    return !tabs.canSave(draft) || PanelTabs().visible.contains {
      $0.title.localizedCaseInsensitiveCompare(draft.name) == .orderedSame
    }
  }

  @ViewBuilder private var editor: some View {
    Text("App tab").font(.title2.weight(.semibold))
    LabeledContent("Tab name") {
      TextField("Tab name", text: $name)
        .labelsHidden()
        .textFieldStyle(.roundedBorder)
        .accessibilityIdentifier("tab-name")
    }
    if duplicate {
      Text("A tab with this name already exists.").foregroundStyle(.red)
    }
    ApplicationList(applications: $applications, context: .tab) {
      Spacer()
    }
    Text("Copies from the apps you choose also appear here. Ignored apps stay excluded.")
      .font(.callout)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
    HStack {
      Spacer()
      Button("Cancel") { editing = false }.keyboardShortcut(.cancelAction)
      Button("Save") {
        guard let draft, !duplicate, tabs.save(draft) else { return }
        editing = false
      }
      .disabled(draft == nil || duplicate)
      .keyboardShortcut(.defaultAction)
      .accessibilityIdentifier("save-tab")
    }
  }
}
