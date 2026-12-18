import AppIntents

struct Select: AppIntent, CustomIntentMigratedAppIntent {
  static let intentClassName = "SelectIntent"

  static let title: LocalizedStringResource = "Select Item in Clipboard History"
  static let description = IntentDescription("""
  Selects an item in Vellune clipboard history.
  Depending on Vellune settings, it might trigger pasting of the selected item.
  """)

  static var parameterSummary: some ParameterSummary {
    Summary("Select \(\.$number) Item in Clipboard History")
  }

  @Parameter(title: "Number", default: 1, requestValueDialog: "What is the number of the item?")
  var number: Int

  func perform() async throws -> some IntentResult & ReturnsValue<String> {
    try await HistoryAccess.shared.authorizeIntent()
    let value = try await MainActor.run { () -> String in
      let history = AppState.shared.history
      let item = try history.itemForIntent(number: number)
      let title = item.title
      if AppState.shared.popup.isClosed() { UserTyping.shared.noteDestination() }
      history.select(item, flags: .currentModifierFlags)
      return title
    }

    return .result(value: value)
  }
}
