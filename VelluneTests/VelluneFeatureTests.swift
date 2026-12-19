import AppKit
import Carbon.HIToolbox
import Defaults
import Security
import SwiftData
import SwiftUI
import Testing
@testable import Vellune

extension SharedStateTests {
  @MainActor
  struct VelluneFeatureTests {
    private let history = History.shared
    private let savedSeparator = Defaults[.batchSeparator]
    private let savedBatch = Defaults[.batchEnabled]
    private let savedPin = Defaults[.pinOrder]

    init() {
      history.resetFilters()
      history.clearAll()
    }

    private func cleanUp() {
      history.resetFilters()
      history.clearAll()
      Defaults[.pinOrder] = savedPin
      Defaults[.batchSeparator] = savedSeparator
      Defaults[.batchEnabled] = savedBatch
    }

    private func add(_ string: String, source: String? = nil) -> HistoryItemDecorator {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue, value: Data(string.utf8))]
      item.title = string
      item.application = source
      return history.add(item)
    }

    @Test func defaultsAreLocalAndOptional() {
      defer { cleanUp() }
      #expect(Defaults[.showApplicationIcons])
      #expect(Defaults[.previewCards])
      #expect(!Defaults[.previewOnLeft])
      #expect(Defaults[.appLanguage] == .system)
      #expect(Defaults[.accent] == .vellune)
      #expect(Defaults[.panelLayout] == .horizontal)
      #expect(Defaults[.placement] == .center)
      #expect(Defaults[.verticalPlacement] == .center)
      #expect(Defaults[.glassEnabled])
      #expect(!Defaults[.hideFromCapture])
      #expect(!Defaults[.unlockWithTouchID])
      #expect(!Defaults[.typingEnabled])
      #expect(!Defaults[.batchEnabled])
      #expect(!Defaults[.automaticUpdates])
      #expect(!Defaults[.notificationsEnabled])
      #expect(!Defaults[.notificationPreviews])
      #expect(Defaults[.clipboardExpiry] == 0)
      #expect(Defaults[.historyExpiry] == 0)
      #expect(!Storage.shared.isProtected)
    }

    @Test func customAccentSurvivesSwitchingToAPreset() throws {
      let original = Defaults[.accent]
      let color = Defaults[.customAccent]
      defer {
        Defaults[.accent] = original
        Defaults[.customAccent] = color
      }
      Defaults[.customAccent] = Color(.sRGB, red: 0.2, green: 0.4, blue: 0.6)
      Defaults[.accent] = .blue
      #expect(Defaults[.accent].preset?.color == Color.blue)
      Defaults[.accent] = .custom
      let restored = try #require(NSColor(Defaults[.customAccent]).usingColorSpace(.sRGB))
      #expect(abs(restored.redComponent - 0.2) < 0.001)
      #expect(abs(restored.greenComponent - 0.4) < 0.001)
      #expect(abs(restored.blueComponent - 0.6) < 0.001)
    }

    @Test func layoutDraftRetainsPositionsWithoutChangingPreferences() {
      defer { cleanUp() }
      let original = PanelPlacement.current
      let language = Defaults[.appLanguage]
      var choices = SetupChoices()
      choices.language = .simplifiedChinese
      #expect(Defaults[.appLanguage] == language)
      #expect(choices.layout == .horizontal)
      #expect(choices.position == .center)
      choices.position = .bottom
      choices.layout = .vertical
      #expect(choices.position == .center)
      choices.position = .left
      choices.layout = .horizontal
      #expect(choices.position == .bottom)
      choices.layout = .vertical
      #expect(choices.position == .left)
      #expect(PanelPlacement.current == original)
    }

    @Test func panelLayoutHasIndependentPositionsAndSizes() {
      let layout = Defaults[.panelLayout]
      let horizontal = Defaults[.placement]
      let vertical = Defaults[.verticalPlacement]
      let centerSize = Defaults[.centerSize]
      let sideSize = Defaults[.verticalSize]
      defer {
        Defaults[.panelLayout] = layout
        Defaults[.placement] = horizontal
        Defaults[.verticalPlacement] = vertical
        Defaults[.centerSize] = centerSize
        Defaults[.verticalSize] = sideSize
        cleanUp()
      }

      Defaults[.panelLayout] = .horizontal
      Defaults[.placement] = .center
      let customCenter = CGSize(width: 975, height: 317)
      Defaults[PanelPlacement.current.sizePreference] = customCenter
      Defaults[.placement] = .top
      var choices = SetupChoices()
      choices.layout = .vertical
      choices.position = .right
      choices.placement.save()
      #expect(PanelPlacement.current == PanelPlacement(layout: .vertical, position: .right))
      let customSide = CGSize(width: 388, height: 608)
      Defaults[PanelPlacement.current.sizePreference] = customSide
      Defaults[.verticalPlacement] = .center
      #expect(Defaults[PanelPlacement.current.sizePreference] == Defaults[.verticalCenterSize])
      Defaults[.verticalPlacement] = .left
      #expect(Defaults[PanelPlacement.current.sizePreference] == customSide)
      Defaults[.panelLayout] = .horizontal
      #expect(PanelPlacement.current.position == .top)
      #expect(Defaults[PanelPlacement.current.sizePreference] == Defaults[.horizontalSize])
      Defaults[.placement] = .center
      #expect(Defaults[PanelPlacement.current.sizePreference] == customCenter)
      Defaults[.panelLayout] = .vertical
      #expect(PanelPlacement.current.position == .left)
    }

    @Test func releasingAfterOneShortcutAllowsSearchEvenWithCapsLock() {
      defer { cleanUp() }
      var state = PopupState.opening
      #expect(state.changedModifiers([.command, .capsLock]) == .passThrough)
      #expect(state == .opening)
      #expect(state.changedModifiers([.capsLock]) == .passThrough)
      #expect(state == .toggle)
      #expect(state.pressedPrimaryKey(matchesShortcut: false) == .passThrough)
      #expect(state.pressedPrimaryKey(matchesShortcut: true) == .close)
    }

    @Test func repeatedHotkeyAdvancesAndAcceptsExactlyOnce() {
      defer { cleanUp() }
      var state = PopupState.opening
      #expect(state.pressedPrimaryKey(matchesShortcut: true) == .advance)
      #expect(state == .cycle)
      #expect(state.pressedPrimaryKey(matchesShortcut: true) == .advance)
      #expect(state.changedModifiers([.command]) == .passThrough)
      #expect(state.changedModifiers([.capsLock]) == .accept)
      #expect(state.changedModifiers([]) == .passThrough)
      #expect(state == .toggle)
    }

    @Test func intentNumbersReferToTheVisibleHistory() throws {
      defer { cleanUp() }
      let item = add("one")
      #expect(try history.itemForIntent(number: 1) == item)
      for number in [Int.min, 0, 2, Int.max] {
        #expect(throws: AppIntentError.notFound) { try history.itemForIntent(number: number) }
      }
      history.setCategory(.images)
      #expect(throws: AppIntentError.notFound) { try history.itemForIntent(number: 1) }
    }

    @Test func emptyCategoryCannotOverwriteTheClipboard() {
      defer { cleanUp() }
      _ = add("notes")
      history.setCategory(.images)
      let pasteboard = NSPasteboard.general
      pasteboard.clearContents()
      pasteboard.setString("keep", forType: .string)
      let original = pasteboard.changeCount
      AppState.shared.select(flags: [])
      #expect(pasteboard.changeCount == original)
      #expect(pasteboard.string(forType: .string) == "keep")
    }

    @Test func selectionActionsRespectBothPreferences() throws {
      let savedPaste = Defaults[.pasteByDefault]
      let savedPlain = Defaults[.removeFormattingByDefault]
      defer {
        Defaults[.pasteByDefault] = savedPaste
        Defaults[.removeFormattingByDefault] = savedPlain
        cleanUp()
      }

      for paste in [false, true] {
        for plain in [false, true] {
          Defaults[.pasteByDefault] = paste
          Defaults[.removeFormattingByDefault] = plain
          let copyKey: NSEvent.ModifierFlags = paste ? .option : .command
          let pasteKey: NSEvent.ModifierFlags = paste ? .command : .option
          let defaultAction = try #require(HistoryItemAction.resolve([]))
          #expect(defaultAction.paste == paste)
          #expect(defaultAction.plain == plain)
          #expect(HistoryItemAction.shortcut(for: []) == nil)
          #expect(HistoryItemAction.shortcut(for: copyKey) == .copy)
          #expect(HistoryItemAction.shortcut(for: pasteKey) == (plain ? .pasteWithoutFormatting : .paste))
          #expect(HistoryItemAction.shortcut(for: pasteKey.union(.shift)) == (plain ? .paste : .pasteWithoutFormatting))
          #expect(HistoryItemAction.resolve(copyKey.union(.shift))?.paste == nil)
          #expect(HistoryItemAction.resolve([.command, .option])?.paste == nil)
          #expect(HistoryItemAction.resolve(.control)?.paste == nil)
          let copy = try #require(HistoryItemAction.resolve(copyKey))
          #expect(!copy.paste && !copy.plain)
        }
      }
    }

    @Test func reverseSelectionPreservesPasteOrderAndRenumbersAfterRemoval() throws {
      let navigator = AppState.shared.navigator
      defer {
        navigator.select()
        cleanUp()
      }
      _ = add("one")
      _ = add("two")
      _ = add("three")
      let items = Array(history.items)
      try #require(items.count == 3)
      navigator.select(item: items[2])
      navigator.extendSelection(from: items[2], to: items[0], isRange: true)
      #expect(navigator.selection == Array(items.reversed()))
      #expect(items.map(\.selectionIndex) == [2, 1, 0])
      navigator.addToSelection(item: items[0])
      #expect(navigator.selection == [items[2], items[1]])
      #expect(navigator.leadHistoryItem == items[1])
      #expect(items.map(\.selectionIndex) == [-1, 1, 0])
    }

    @Test func shortcutConflictsDoNotDisplaceSearchPinsOrNumberedItems() throws {
      defer { cleanUp() }
      let shortcuts = PanelShortcuts()
      let search = try #require(shortcuts.bindings[.search])
      #expect(shortcuts.validate(search, for: .search) == .allow)
      #expect(shortcuts.validate(search, for: .clearHistory) != .allow)
      #expect(shortcuts.validate(.init(.one, modifiers: [.command]), for: .popup, language: .simplifiedChinese)
              == .disallow(reason: "此快捷键已用于选择带编号的记录。"))
      #expect(shortcuts.validate(.init(.one, modifiers: [.command]), for: .pauseRecording) != .allow)
      #expect(shortcuts.validate(.init(.nine, modifiers: [.option]), for: .settings) != .allow)
      #expect(shortcuts.validate(.init(.escape), for: .clearHistoryAll) != .allow)
      let pin = add("Pinned note")
      history.updatePin(pin.item, to: "b")
      #expect(pin.item.pin == "b")
      #expect(shortcuts.validate(.init(.b, modifiers: [.command]), for: .search) != .allow)
      #expect(shortcuts.validate(.init(.b, modifiers: [.command, .option]), for: .search) == .allow)
    }

    @Test func shortcutsFollowCategoriesAndNewCopies() {
      defer { cleanUp() }
      let first = add("https://example.org")
      let other = add("notes")
      history.setCategory(.links)
      #expect(Array(history.items) == [first])
      #expect(first.shortcuts.first?.description == "⌘1")
      let next = add("https://swift.org")
      #expect(Array(history.items) == [next, first])
      #expect(first.shortcuts.first?.description == "⌘2")
      history.setCategory(.text)
      #expect(Array(history.items) == [other])
      #expect(other.shortcuts.first?.description == "⌘1")
      history.togglePin(other)
      history.setCategory(.pinned)
      #expect(Array(history.items) == [other])
      history.togglePin(other)
      #expect(history.items.isEmpty)
      history.resetFilters()
      #expect(history.items.count == 3)
    }

    @Test func appTabsFilterExistingAndNewCopiesAlongsideSearchAndPins() throws {
      defer { cleanUp() }
      let dev = try #require(AppTab(name: "Dev", applications: ["com.apple.dt.Xcode", "com.microsoft.VSCode"]))
      let docs = add("https://swift.org", source: "com.apple.dt.Xcode")
      let code = add("let answer = 42", source: "com.microsoft.VSCode")
      let other = add("https://example.com", source: "com.apple.Safari")
      history.togglePin(docs)
      history.setCategory(.applications(dev))
      #expect(history.pinnedItems == [docs])
      #expect(history.unpinnedItems == [code])
      #expect(code.shortcuts.first?.description == "⌘1")
      let recent = add("swift test", source: "COM.APPLE.DT.XCODE")
      _ = add("swift unrelated")
      #expect(history.unpinnedItems == [recent, code])
      #expect(recent.shortcuts.first?.description == "⌘1")
      history.searchQuery = "swift"
      history.setCategory(.links)
      #expect(Array(history.items) == [docs])
      history.setCategory(.applications(dev))
      #expect(history.pinnedItems == [docs])
      #expect(history.unpinnedItems == [recent])
      history.resetFilters()
      history.setCategory(.links)
      #expect(history.items.contains(docs))
      #expect(history.items.contains(other))
      history.resetFilters()
      #expect(history.items.count == 5)
    }

    @Test func savedAppTabsRespectOrderAndHiddenFilters() throws {
      defer { cleanUp() }
      let original = Defaults[.panelTabs]
      defer { Defaults[.panelTabs] = original }
      var tabs = PanelTabs()
      let dev = try #require(AppTab(name: "Dev", applications: ["com.apple.dt.Xcode"]))
      tabs.save(dev)
      tabs.setVisible(false, for: .text)
      Defaults[.panelTabs] = tabs
      #expect(Defaults[.panelTabs].visible == [.all, .links, .images, .files, .pinned, .applications(dev)])
    }

    @Test func staleUnpinnedEntriesExpireEvenWhenFiltered() throws {
      defer { cleanUp() }
      let pin = add("keep")
      let old = add("old")
      let fresh = add("new")
      history.togglePin(pin)
      pin.item.lastCopiedAt = .distantPast
      old.item.lastCopiedAt = .distantPast
      history.setCategory(.links)
      history.expireHistory(interval: 300, now: .now)
      history.resetFilters()
      #expect(history.items.count == 2)
      #expect(history.items.contains(pin))
      #expect(history.items.contains(fresh))
      #expect(try Storage.shared.context.fetchCount(FetchDescriptor<HistoryItem>()) == 2)
    }

    @Test func returnShortcutsKeepPasteAndTypingSeparate() throws {
      func keyDown(_ modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                                      timestamp: 0, windowNumber: 0, context: nil,
                                      characters: "\r", charactersIgnoringModifiers: "\r",
                                      isARepeat: false, keyCode: UInt16(kVK_Return)))
      }

      let shortcuts = PanelShortcuts()
      let paste = try keyDown(.option)
      let type = try keyDown(.control)
      #expect(shortcuts.command(for: paste) == nil)
      #expect(KeyChord(paste) == .selectCurrentItem)
      #expect(HistoryItemAction.resolve(paste.modifierFlags)?.paste == true)
      #expect(shortcuts.command(for: type) == .typeText)
      #expect(HistoryItemAction.resolve(type.modifierFlags)?.paste == nil)
    }

    @Test func pasteWaitsForInvocationKeysAndCancelsOnFocusChange() {
      #expect(UserTyping.readiness(target: 42, frontmost: 42, flags: .option) == .wait)
      #expect(UserTyping.readiness(target: 42, frontmost: 42, flags: [.command, .shift]) == .wait)
      #expect(UserTyping.readiness(target: 42, frontmost: 42, flags: .capsLock) == .ready)
      #expect(UserTyping.readiness(target: 42, frontmost: 7, flags: .option) == .cancel)
      #expect(UserTyping.readiness(target: 42, frontmost: nil, flags: []) == .cancel)
    }

    @Test func pasteKeyPairDoesNotCarryOptionOrTouchTheClipboard() throws {
      let original = NSPasteboard.general.changeCount
      let events = try #require(UserTyping.pasteEvents())
      #expect(events.map(\.type) == [.keyDown, .keyUp])
      for event in events {
        #expect(event.flags.contains(.maskCommand))
        #expect(!event.flags.contains(.maskAlternate))
      }
      #expect(NSPasteboard.general.changeCount == original)
    }

    @Test func unicodeKeyEventsRoundTripWithoutPostingOrUsingThePasteboard() throws {
      defer { cleanUp() }
      let source = try #require(CGEventSource(stateID: .privateState))
      let original = NSPasteboard.general.changeCount
      let sample = "笔记 e\u{301} 🌔 👩‍💻"
      let input = try #require(TypingPlan.chunks(for: sample))
      var restored: [UInt16] = []
      for units in input {
        let events = try #require(UserTyping.events(for: units, source: source))
        #expect(events.map(\.type) == [.keyDown, .keyUp])
        for event in events {
          var count = 0
          var output = [UInt16](repeating: 0, count: TypingPlan.maxUnitsPerEvent)
          event.keyboardGetUnicodeString(maxStringLength: TypingPlan.maxUnitsPerEvent,
                                         actualStringLength: &count, unicodeString: &output)
          #expect(Array(output.prefix(count)) == units)
          #expect(event.flags.isEmpty)
          if event.type == .keyDown { restored.append(contentsOf: output.prefix(count)) }
        }
      }
      #expect(restored == Array(sample.utf16))
      #expect(UserTyping.events(for: [], source: source) == nil)
      #expect(NSPasteboard.general.changeCount == original)
    }

    @Test func nativeBatchCopyUsesFullTextAndDoesNotRecordItself() {
      defer { cleanUp() }
      Defaults[.batchEnabled] = true
      Defaults[.batchSeparator] = .tab
      let long = String(repeating: "字", count: 12000)
      let first = add(long)
      let second = add("🌿")
      #expect(Clipboard.shared.copyBatch([second, first], plain: false))
      #expect(NSPasteboard.general.string(forType: .string) == "🌿\t" + long)
      Clipboard.shared.checkForChangesInPasteboard()
      #expect(history.items.count == 2)
    }

    @Test func timerClearsAnUnchangedPasteboardButLeavesANewerWrite() {
      defer { cleanUp() }
      let original = Defaults[.clipboardExpiry]
      let pasteboard = NSPasteboard.general
      let retention = Retention.shared
      defer {
        retention.invalidatePasteboard()
        Defaults[.clipboardExpiry] = original
      }
      Defaults[.clipboardExpiry] = 15
      pasteboard.clearContents()
      pasteboard.setString("old", forType: .string)
      let counter = pasteboard.changeCount
      pasteboard.clearContents()
      pasteboard.setString("latest", forType: .string)
      retention.observedCopy(changeCount: counter, date: .now - 20)
      #expect(pasteboard.string(forType: .string) == "latest")
      retention.observedCopy(changeCount: pasteboard.changeCount, date: .now - 20)
      #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func nativeBatchPreservesFileOrderAndOtherRepresentations() throws {
      defer { cleanUp() }
      let history = History.shared
      let file = HistoryItem()
      Storage.shared.context.insert(file)
      let url = URL(fileURLWithPath: "/tmp/Vellune example.pdf")
      file.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.fileURL.rawValue,
                                          value: url.dataRepresentation)]
      file.title = file.generateTitle()
      let first = history.add(file)
      let second = add("Second")
      #expect(Clipboard.shared.copyBatch([first, second], plain: false))
      let written = try #require(NSPasteboard.general.pasteboardItems)
      try #require(written.count == 2)
      #expect(written[0].string(forType: .fileURL) == url.absoluteString)
      #expect(written[1].string(forType: .string) == "Second")
    }

    @Test func recordingWaitsForSetupAndLocalHistoryReopensWithoutSetup() async throws {
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let first = Storage(root: root, temporary: false)
      try await first.prepare()
      #expect(!first.ready && !first.canCapture && first.needsSetup)
      let local = try StoreManifest.open(in: root).active.directory(in: root)
      #expect(!files.fileExists(atPath: local.path))

      let resumed = Storage(root: root, temporary: false)
      try await resumed.prepare()
      #expect(!resumed.canCapture && resumed.needsSetup)
      try await resumed.finishSetup(protected: false)
      #expect(resumed.canCapture && !resumed.isProtected && !resumed.needsSetup)
      #expect(files.fileExists(atPath: local.appendingPathComponent("History.sqlite").path))

      let reopened = Storage(root: root, temporary: false)
      try await reopened.prepare()
      #expect(reopened.canCapture && !reopened.needsSetup)
      do {
        try await reopened.finishSetup(protected: true)
        Issue.record("Setup must never replace an existing history")
      } catch StoreManifest.Failure.invalidTransition {
        #expect(!reopened.isProtected)
      }
    }

    @Test func onlyAccessFailuresOfferInteractiveUnlock() {
      for status in [errSecInteractionRequired, errSecInteractionNotAllowed, errSecAuthFailed, errSecUserCanceled] {
        #expect(KeychainStore.Failure(status: status).needsAccess)
      }
      for status in [errSecItemNotFound, errSecDecode, errSecNotAvailable] {
        #expect(!KeychainStore.Failure(status: status).needsAccess)
      }
    }

    @Test func untrustedKeyPausesStartupWithoutChangingKeychainUIState() async throws {
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let initial = try StoreManifest.open(in: root)
      let state = try initial.staging(in: root).committing(in: root).cleaned(in: root)
      let store = KeychainStore(id: state.active.id)

      // An empty trusted-app list reproduces the ACL challenge after re-signing.
      var access: SecAccess?
      let status = SecAccessCreate("Vellune test" as CFString, [] as CFArray, &access)
      try #require(status == errSecSuccess)
      let acl = try #require(access)
      let item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "io.github.zacharyhuo.Vellune.history." + state.active.id.uuidString,
        kSecAttrAccount as String: "history-key-v2",
        kSecAttrAccess as String: acl,
        kSecValueData as String: Data(repeating: 7, count: 32)
      ]
      let added = SecItemAdd(item as CFDictionary, nil)
      try #require(added == errSecSuccess)
      defer { try? store.remove() }

      var before: DarwinBoolean = false
      var after: DarwinBoolean = false
      let original = SecKeychainGetUserInteractionAllowed(&before)
      try #require(original == errSecSuccess)
      let storage = Storage(root: root, temporary: false)
      do {
        try await storage.prepare()
        Issue.record("An untrusted build must not open protected history silently")
      } catch let failure as KeychainStore.Failure {
        #expect(failure.needsAccess)
      }
      let restored = SecKeychainGetUserInteractionAllowed(&after)
      try #require(restored == errSecSuccess)
      #expect(before.boolValue == after.boolValue)
      #expect(!storage.ready && !storage.canCapture && !storage.busy)
      #expect(try StoreManifest.open(in: root) == state)
    }

    @Test func creatingAVaultNeverOverwritesAnExistingKey() throws {
      let store = KeychainStore(id: UUID())
      let original = Data(repeating: 1, count: 32)
      try store.create(original)
      defer { try? store.remove() }
      #expect(throws: HistoryVault.Failure.alreadyExists) { try store.create(Data(repeating: 2, count: 32)) }
      #expect(try store.read() == original)
    }

    @Test func encryptedSetupUsesOneKeyAndReopensWithoutALocalDatabase() async throws {
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let storage = Storage(root: root, temporary: false)
      try await storage.prepare()
      let unused = try StoreManifest.open(in: root).active.directory(in: root)
      try await storage.finishSetup(protected: true)
      let active = try StoreManifest.open(in: root).active
      let secrets = KeychainStore(id: active.id)
      defer { try? secrets.remove() }
      #expect(active.protected && storage.isProtected && storage.canCapture)
      #expect(!files.fileExists(atPath: unused.path))
      let key = try secrets.read()
      try #require(key?.count == 32)
      let entry = HistoryItem()
      entry.title = "First private copy"
      storage.context.insert(entry)
      storage.commitChanges()
      #expect(await storage.flush())
      #expect(try secrets.read() == key)
      let names = try files.contentsOfDirectory(atPath: active.directory(in: root).path)
      #expect(names.count == 2 && !names.contains("History.sqlite"))

      let reopened = Storage(root: root, temporary: false)
      try await reopened.prepare()
      #expect(!reopened.needsSetup && reopened.isProtected && reopened.canCapture)
      #expect(try reopened.context.fetch(FetchDescriptor<HistoryItem>()).first?.title == "First private copy")
    }

    @Test func interruptedSetupPreservesRecordsWrittenByAnOlderBuild() async throws {
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let pending = try StoreManifest.open(in: root)
      let local = pending.active.directory(in: root)
      try files.createDirectory(at: local, withIntermediateDirectories: true)
      // A pre-wizard build would read the reserved location as a local store.
      let config = ModelConfiguration(url: local.appendingPathComponent("History.sqlite"))
      let legacy = try ModelContainer(for: HistoryItem.self, configurations: config)
      let entry = HistoryItem()
      entry.title = "Saved by an older version"
      legacy.mainContext.insert(entry)
      try legacy.mainContext.save()

      let resumed = Storage(root: root, temporary: false)
      try await resumed.prepare()
      #expect(resumed.needsSetup && !resumed.canCapture)
      try await resumed.finishSetup(protected: true)
      let secrets = KeychainStore(id: try StoreManifest.open(in: root).active.id)
      defer { try? secrets.remove() }
      let reopened = Storage(root: root, temporary: false)
      try await reopened.prepare()
      #expect(reopened.isProtected)
      #expect(try reopened.context.fetch(FetchDescriptor<HistoryItem>()).first?.title == "Saved by an older version")
    }

    @Test func failedSetupCanRetryWithoutEnablingRecording() async throws {
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let storage = Storage(root: root, temporary: false)
      try await storage.prepare()
      // Block a journal write without modifying the login Keychain.
      let manifest = root.appendingPathComponent("storage-v1.json")
      try files.removeItem(at: manifest)
      try files.createDirectory(at: manifest, withIntermediateDirectories: false)
      do {
        try await storage.finishSetup(protected: true)
        Issue.record("A storage failure must leave setup pending")
      } catch {
        #expect(storage.needsSetup && !storage.canCapture && !storage.busy)
      }
      try files.removeItem(at: manifest)
      try await storage.finishSetup(protected: false)
      #expect(storage.canCapture && !storage.needsSetup)
    }

    @Test func shortRecordsStayEncryptedAndMissingKeyFailsClosed() async throws {
      defer { cleanUp() }
      let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: root) }
      let storage = Storage(root: root, temporary: false)
      try await storage.prepare()
      try await storage.finishSetup(protected: false)
      let entry = HistoryItem()
      storage.context.insert(entry)
      let note = "A short local note"
      entry.title = note
      entry.contents = [HistoryItemContent(type: "public.utf8-plain-text", value: Data(entry.title.utf8))]
      storage.commitChanges()
      try await storage.changeProtection()
      let protected = try StoreManifest.open(in: root).active
      let secrets = KeychainStore(id: protected.id)
      defer { try? secrets.remove() }
      #expect(try secrets.read()?.count == 32)
      let directory = protected.directory(in: root)
      let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      #expect(files.count == 2)
      for file in files {
        #expect(try Data(contentsOf: file).range(of: Data(note.utf8)) == nil)
      }
      try secrets.remove()

      let inaccessible = Storage(root: root, temporary: false)
      do {
        try await inaccessible.prepare()
        Issue.record("A protected profile with no key must refuse to record")
      } catch HistoryVault.Failure.missing {
        #expect(!inaccessible.canCapture && !inaccessible.ready)
      }
      #expect(try StoreManifest.open(in: root).active == protected)
      #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).count == files.count)
      #expect(try secrets.read() == nil)
    }

    @Test func privacyOptionsRedactTheMenuAndNotificationPreview() {
      let unlock = Defaults[.unlockWithTouchID]
      let capture = Defaults[.hideFromCapture]
      defer {
        Defaults[.unlockWithTouchID] = unlock
        Defaults[.hideFromCapture] = capture
        cleanUp()
      }
      Defaults[.unlockWithTouchID] = false
      Defaults[.hideFromCapture] = false
      _ = add("Lunar calendar")
      #expect(HistoryAccess.permitsExternalPreview)
      #expect(AppState.shared.menuIconText == "Lunar calendar")
      Defaults[.hideFromCapture] = true
      #expect(!HistoryAccess.permitsExternalPreview)
      #expect(AppState.shared.menuIconText.isEmpty)
      Defaults[.hideFromCapture] = false
      Defaults[.unlockWithTouchID] = true
      #expect(!HistoryAccess.permitsExternalPreview)
      #expect(AppState.shared.menuIconText.isEmpty)
    }

    @Test func damagedEncryptedRecordCannotStartAnEmptyHistory() async throws {
      defer { cleanUp() }
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let storage = Storage(root: root, temporary: false)
      try await storage.prepare()
      try await storage.finishSetup(protected: false)
      let entry = HistoryItem()
      storage.context.insert(entry)
      let title = "Example large encrypted note"
      entry.title = title
      let data = Data(String(repeating: "Sample text on the local Mac 🌙 ", count: 512).utf8)
      entry.contents = [HistoryItemContent(type: "public.utf8-plain-text", value: data)]
      storage.commitChanges()
      try await storage.changeProtection()
      let active = try StoreManifest.open(in: root).active
      let secrets = KeychainStore(id: active.id)
      defer { try? secrets.remove() }
      let directory = active.directory(in: root)
      let objects = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      try #require(objects.count == 2)
      let object = try #require(objects.first { UUID(uuidString: $0.lastPathComponent) != nil })
      let encrypted = try Data(contentsOf: object)
      try #require(!encrypted.isEmpty)
      #expect(encrypted.range(of: Data(data.prefix(128))) == nil)
      #expect(encrypted.range(of: Data(title.utf8)) == nil)

      var damaged = encrypted
      damaged[damaged.startIndex] ^= 0x01
      try damaged.write(to: object, options: .atomic)
      let loading = Storage(root: root, temporary: false)
      do {
        try await loading.prepare()
        Issue.record("A damaged encrypted object cannot be opened")
      } catch {
        #expect(!loading.ready && !loading.canCapture && !loading.busy)
      }
      #expect(try StoreManifest.open(in: root).active == active)
      #expect(try secrets.read()?.count == 32)
      try encrypted.write(to: object, options: .atomic)
      try await loading.prepare()
      #expect(loading.canCapture && loading.isProtected)
      let recovered = try loading.context.fetch(FetchDescriptor<HistoryItem>())
      #expect(recovered.first?.contents.first?.value == data)
    }

    @Test func unlockRunsForEachPresentationAndFailsClosed() async {
      let saved = Defaults[.unlockWithTouchID]
      defer {
        Defaults[.unlockWithTouchID] = saved
        cleanUp()
      }
      Defaults[.unlockWithTouchID] = false
      var evaluations = 0
      let access = HistoryAccess { _, _ in
        evaluations += 1
        if evaluations == 3 { throw CancellationError() }
        return evaluations < 4
      }
      #expect(await access.authenticate())
      #expect(evaluations == 0)
      #expect(await access.authenticate(force: true))
      Defaults[.unlockWithTouchID] = true
      #expect(await access.authenticate())
      #expect(!(await access.authenticate()))
      #expect(!(await access.authenticate()))
      #expect(evaluations == 4)
      #expect(!access.authenticating)
      #expect(!Storage.shared.isProtected)
    }

    @Test func cancelledUnlockCannotOpenThePanelFromALateReply() async {
      defer { cleanUp() }
      var pending: CheckedContinuation<Bool, Never>?
      let access = HistoryAccess { _, _ in
        await withCheckedContinuation { pending = $0 }
      }
      let request = Task { await access.authenticate(force: true) }
      while pending == nil { await Task.yield() }
      #expect(access.authenticating)
      #expect(!(await access.authenticate(force: true)))
      access.cancel()
      pending?.resume(returning: true)
      #expect(!(await request.value))
      #expect(!access.authenticating)
    }

    @Test func realKeychainMigrationAndReopen() async throws {
      defer { cleanUp() }
      let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: root) }
      let storage = Storage(root: root, temporary: false)
      try await storage.prepare()
      try await storage.finishSetup(protected: false)
      let original = HistoryItem()
      storage.context.insert(original)
      original.title = "Keychain test 🗝"
      original.pin = "j"
      original.lastCopiedAt = Date(timeIntervalSinceReferenceDate: 803_000_000)
      original.contents = [
        HistoryItemContent(type: "public.utf8-plain-text", value: Data(original.title.utf8)),
        HistoryItemContent(type: "public.data", value: Data(repeating: 7, count: 40_000))
      ]
      let record = original.record
      storage.commitChanges()
      let plain = try StoreManifest.open(in: root).active.directory(in: root)
      try await storage.changeProtection()
      let protected = try StoreManifest.open(in: root).active
      let secrets = KeychainStore(id: protected.id)
      defer { try? secrets.remove() }
      #expect(!FileManager.default.fileExists(atPath: plain.path))
      #expect(storage.isProtected && !storage.cleanupPending)
      #expect(try secrets.read()?.count == 32)
      #expect(try FileManager.default.contentsOfDirectory(atPath: protected.directory(in: root).path).count == 2)

      let reopened = Storage(root: root, temporary: false)
      try await reopened.prepare()
      let restored = try reopened.context.fetch(FetchDescriptor<HistoryItem>())
      #expect(ClipRecord.sameHistory([record], restored.map(\.record)))
      let item = try #require(restored.first)
      item.title = "updated"
      reopened.commitChanges()
      #expect(await reopened.flush())
      let disk = Storage(root: root, temporary: false)
      try await disk.prepare()
      #expect(try disk.context.fetch(FetchDescriptor<HistoryItem>()).first?.title == "updated")
      try await disk.changeProtection()
      #expect(!disk.isProtected && !disk.cleanupPending)
      #expect(try secrets.read() == nil)
      #expect(!FileManager.default.fileExists(atPath: protected.directory(in: root).path))
      #expect(try disk.context.fetch(FetchDescriptor<HistoryItem>()).first?.pin == "j")
    }
  }
}
