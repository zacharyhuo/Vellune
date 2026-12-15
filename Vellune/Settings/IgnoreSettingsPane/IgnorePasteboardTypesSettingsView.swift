import Defaults
import SwiftUI

struct IgnorePasteboardTypesSettingsView: View {
  @Default(.ignoredPasteboardTypes) private var types

  var body: some View {
    IgnoreRuleList(
      rules: Binding(get: { types.sorted() }, set: { types = Set($0) }),
      regularExpressions: false
    )
  }
}
