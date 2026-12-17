import AppIntents

struct Delete: AppIntent, CustomIntentMigratedAppIntent {
  static let intentClassName = "DeleteIntent"

  static let title: LocalizedStringResource = "Delete Item from Clipboard History"
  static let description = IntentDescription("Deletes an item from Vellune clipboard history.")

  @Parameter(title: "Number", default: 1)
  var number: Int

  static var parameterSummary: some ParameterSummary {
    Summary("Delete \(\.$number) Item from Clipboard History")
  }

  func perform() async throws -> some IntentResult {
    try await HistoryAccess.shared.authorizeIntent()
    try await MainActor.run {
      let history = AppState.shared.history
      history.delete(try history.itemForIntent(number: number))
    }

    return .result()
  }
}
