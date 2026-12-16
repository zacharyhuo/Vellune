import Defaults
import SwiftUI

struct StorageSettingsPane: View {
  @Default(.enabledPasteboardTypes) private var enabled
  @Default(.size) private var size
  @Default(.sortBy) private var sortBy
  @State private var storageSize = Storage.shared.size

  var body: some View {
    Form {
      Section {
        Toggle(isOn: saves(.files)) { Text("Files", tableName: "StorageSettings") }
        Toggle(isOn: saves(.images)) { Text("Images", tableName: "StorageSettings") }
        Toggle(isOn: saves(.text)) { Text("Text", tableName: "StorageSettings") }
      } header: {
        Text("Save", tableName: "StorageSettings")
      } footer: {
        Text("SaveDescription", tableName: "StorageSettings")
      }

      Section {
        IntegerSetting(label: Text("Size", tableName: "StorageSettings"),
                       value: $size, range: 1...999)
          .accessibilityIdentifier("history-size")
          .help(Text("SizeTooltip", tableName: "StorageSettings"))
        Picker(selection: $sortBy) {
          ForEach(Sorter.By.allCases) { mode in Text(mode.description) }
        } label: {
          Text("SortBy", tableName: "StorageSettings")
        }
        .help(Text("SortByTooltip", tableName: "StorageSettings"))
        if !storageSize.isEmpty {
          LabeledContent("Space used", value: storageSize)
            .help(Text("CurrentSizeTooltip", tableName: "StorageSettings"))
        }
      }
    }
  }

  private func saves(_ group: StorageType) -> Binding<Bool> {
    Binding(
      get: { enabled.isSuperset(of: group.types) },
      set: { store in
        if store {
          enabled.formUnion(group.types)
        } else {
          enabled.subtract(group.types)
        }
      }
    )
  }
}
