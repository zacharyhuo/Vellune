import Carbon.HIToolbox
import KeyboardShortcuts
import SwiftUI

/// A shortcut is one value. Keep its center and the clear button independent
/// of text editing, caret placement and the width of the focus ring.
struct ShortcutRecorder: View {
  let command: PanelCommand
  @Binding var shortcut: KeyboardShortcuts.Shortcut?
  let identifier: String
  var language: AppLanguage = .current
  @State private var monitor: Any?
  @State private var previouslyEnabled = true
  @State private var error: String?
  @State private var systemConflict: KeyboardShortcuts.Shortcut?

  var body: some View {
    ZStack(alignment: .trailing) {
      Button(action: record) {
        Group {
          if let shortcut {
            Text(verbatim: shortcut.description).fontWeight(.medium)
          } else {
            Text(monitor == nil ? "Record shortcut" : "Press shortcut").foregroundStyle(.secondary)
          }
        }
        .lineLimit(1)
        .padding(.horizontal, shortcut == nil ? 6 : 24)
        .frame(width: 148, height: 28)
        .background(Color(nsColor: .textBackgroundColor), in: Capsule())
        .overlay { Capsule().strokeBorder(.primary.opacity(0.12)) }
        .overlay {
          if monitor != nil { Capsule().stroke(.tint, lineWidth: 3) }
        }
        .contentShape(Capsule())
      }
      .accessibilityLabel(Text(LocalizedStringKey(command.titleKey)))
      .accessibilityValue(Text(verbatim: shortcut?.description ?? ""))
      .accessibilityIdentifier(identifier)

      if shortcut != nil {
        Button {
          stop()
          shortcut = nil
        } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            .frame(width: 26, height: 26).contentShape(Circle())
        }
        .accessibilityLabel(Text("Clear shortcut"))
        .accessibilityIdentifier(identifier + "-clear")
      }
    }
    .buttonStyle(.plain)
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    .onDisappear(perform: stop)
    .alert(Text(verbatim: error ?? ""), isPresented: Binding(
      get: { error != nil }, set: { if !$0 { error = nil } }
    )) { Button("Close", role: .cancel) {} }
    .alert("This shortcut is already used by macOS.", isPresented: Binding(
      get: { systemConflict != nil }, set: { if !$0 { systemConflict = nil } }
    ), presenting: systemConflict) { candidate in
      Button("Use Anyway") { shortcut = candidate }
      Button("Cancel", role: .cancel) {}
    }
  }

  private func record() {
    guard monitor == nil else { return }
    previouslyEnabled = KeyboardShortcuts.isEnabled
    KeyboardShortcuts.isEnabled = false
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { event in
      guard event.type == .keyDown else { stop(); return event }
      guard !event.isARepeat, let candidate = KeyboardShortcuts.Shortcut(event: event) else { return nil }
      let key = Int(event.keyCode)
      if candidate.modifiers.isEmpty {
        switch key {
        case kVK_Tab: stop(); return event
        case kVK_Escape: stop(); return nil
        case kVK_Delete, kVK_ForwardDelete: stop(); shortcut = nil; return nil
        default: break
        }
      }
      let functionKeys = NSEvent.SpecialKey.f1.rawValue...NSEvent.SpecialKey.f35.rawValue
      let functionKey = event.specialKey.map { functionKeys.contains($0.rawValue) } ?? false
      guard functionKey || !candidate.modifiers.isDisjoint(with: [.command, .control, .option]) else {
        NSSound.beep()
        return nil
      }
      stop()
      if case .disallow(let reason) = PanelShortcuts.shared.validate(candidate, for: command, language: language) {
        error = reason
      } else if candidate != shortcut, conflicts(candidate, in: NSApp.mainMenu) {
        error = language.localized("This shortcut is already used by a menu command.")
      } else if candidate.isTakenBySystem {
        systemConflict = candidate
      } else {
        shortcut = candidate
      }
      return nil
    }
  }

  private func conflicts(_ candidate: KeyboardShortcuts.Shortcut, in menu: NSMenu?) -> Bool {
    guard let equivalent = candidate.nsMenuItemKeyEquivalent else { return false }
    return menu?.items.contains { item in
      let key = item.keyEquivalent
      var flags = item.keyEquivalentModifierMask
      if key.lowercased() != key { flags.insert(.shift) }
      return (key.lowercased() == equivalent && flags == candidate.modifiers)
        || conflicts(candidate, in: item.submenu)
    } == true
  }

  private func stop() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
    KeyboardShortcuts.isEnabled = previouslyEnabled
  }
}
