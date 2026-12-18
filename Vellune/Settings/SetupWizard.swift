import Defaults
import KeyboardShortcuts
import LaunchAtLogin
import SwiftUI

/// The recorder and switches edit a draft only. The app commits the store
/// before any shortcut, layout, placement or login preference takes effect.
struct SetupChoices {
  var language: AppLanguage

  init(language: AppLanguage = Defaults[.appLanguage]) {
    self.language = language
  }

  var shortcut = KeyboardShortcuts.Name.popup.shortcut
  var layout: PanelLayout = .horizontal
  private var horizontalPosition: PanelPosition = .center
  private var verticalPosition: PanelPosition = .center

  var position: PanelPosition {
    get { layout == .horizontal ? horizontalPosition : verticalPosition }
    set {
      if layout == .horizontal { horizontalPosition = newValue } else { verticalPosition = newValue }
    }
  }

  var placement: PanelPlacement {
    PanelPlacement(layout: layout, position: position)
  }

  var encrypt = false
  var launchAtLogin = LaunchAtLogin.isEnabled
}

struct SetupWizard: View {
  private enum Step: Int, CaseIterable {
    case shortcut, layout, position, privacy

    var title: LocalizedStringKey {
      switch self {
      case .shortcut: "Welcome to Vellune"
      case .layout: "Choose a layout"
      case .position: "Where should Vellune appear?"
      case .privacy: "Privacy and startup"
      }
    }

    var detail: LocalizedStringKey {
      switch self {
      case .shortcut: "Choose a shortcut to open your clipboard history."
      case .layout: "Browse large cards side by side or scroll through a compact list."
      case .position: "Slide in from an edge or fade in at the center."
      case .privacy: "Vellune starts recording new copies when you finish."
      }
    }
  }

  let onFinish: (SetupChoices) async throws -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var step = Step.shortcut
  @State private var choices = SetupChoices()
  @State private var saving = false
  @State private var failed = false

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 0) {
        illustration
          .accessibilityHidden(true)
        Text(step.title)
          .font(.system(size: 24, weight: .semibold))
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("setup-title")
          .padding(.top, 10)
        Text(step.detail)
          .font(.body)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 346)
          .padding(.top, 7)
        VStack(spacing: 0) { controls }
          .frame(maxWidth: 384)
          .padding(.top, 24)
      }
      .multilineTextAlignment(.center)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("setup-content")
      .id(step)
      .transition(.opacity)
      .frame(maxHeight: .infinity)
      .overlay(alignment: .bottom) {
        if step == .shortcut, choices.shortcut != KeyboardShortcuts.Name.popup.initialShortcut {
          Button("Restore default shortcut") { choices.shortcut = KeyboardShortcuts.Name.popup.initialShortcut }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .accessibilityIdentifier("setup-restore")
            .padding(.bottom, 12)
        }
      }

      navigation
    }
    .padding(.horizontal, 32)
    .padding(.bottom, 24)
    .background {
      RadialGradient(colors: [Color.accentColor.opacity(0.14), .clear],
                     center: UnitPoint(x: 0.5, y: 0.12), startRadius: 0, endRadius: 280)
    }
    .overlay(alignment: .topTrailing) {
      if step == .shortcut {
        HStack(spacing: 5) {
          Image(systemName: "globe").foregroundStyle(.secondary).accessibilityHidden(true)
          LanguagePicker(selection: $choices.language)
            .labelsHidden()
            .accessibilityIdentifier("setup-language")
        }
        .fixedSize()
        .padding(.top, 14)
        .padding(.trailing, 16)
      }
    }
    .disabled(saving)
    .alert("Could not set up history.", isPresented: $failed) {
      Button("Close", role: .cancel) {}
    } message: {
      Text("Recording is still off. Check your login Keychain and available disk space, then try again.")
    }
    .environment(\.locale, choices.language.locale)
  }

  @ViewBuilder private var illustration: some View {
    switch step {
    case .shortcut:
      Image(nsImage: NSApp.applicationIconImage)
        .resizable()
        .scaledToFit()
        .frame(width: 96, height: 96)
    case .layout, .position:
      PlacementPreview(layout: choices.layout, position: step == .layout ? .center : choices.position)
    case .privacy:
      Image(systemName: choices.encrypt ? "lock.shield.fill" : "shield.lefthalf.filled")
        .resizable()
        .scaledToFit()
        .frame(height: 54)
        .fontWeight(.medium)
        .foregroundStyle(Color.accentColor.gradient)
        .contentTransition(.symbolEffect(.replace))
    }
  }

  @ViewBuilder private var controls: some View {
    switch step {
    case .shortcut:
      HStack(spacing: 12) {
        Label("Show or hide Vellune", systemImage: "keyboard")
        Spacer(minLength: 0)
        ShortcutRecorder(command: .popup, shortcut: $choices.shortcut,
                         identifier: "setup-shortcut", language: choices.language)
      }
      .padding(16)
      .background(.regularMaterial, in: .rect(cornerRadius: 18))
    case .layout:
      PanelLayoutPicker(layout: $choices.layout)
        .labelsHidden()
        .controlSize(.extraLarge)
        .accessibilityIdentifier("setup-layout")
    case .position:
      PanelPositionPicker(layout: choices.layout, position: $choices.position)
        .labelsHidden()
        .controlSize(.extraLarge)
        .accessibilityIdentifier("setup-position")
    case .privacy:
      VStack(spacing: 9) {
        Toggle(isOn: $choices.encrypt) {
          VStack(alignment: .leading, spacing: 2) {
            Text("Encrypt clipboard history")
            Text("Protect local history with your login Keychain.")
              .font(.callout)
              .foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("setup-encryption")
        Divider()
        Toggle(isOn: $choices.launchAtLogin) {
          Text("LaunchAtLogin", tableName: "GeneralSettings")
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("setup-login")
        Divider()
        AccessibilityRow()
          .accessibilityIdentifier("setup-accessibility")
      }
      .multilineTextAlignment(.leading)
      .toggleStyle(.switch)
      .padding(16)
      .background(.regularMaterial, in: .rect(cornerRadius: 18))
    }
  }

  private var navigation: some View {
    HStack {
      if step == .shortcut {
        Button("Use Defaults") { finish(SetupChoices(language: choices.language)) }
          .buttonStyle(.borderless)
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("setup-defaults")
      } else {
        Button {
          advance(by: -1)
        } label: {
          navigationLabel("Back")
        }
        .buttonStyle(.bordered)
        .keyboardShortcut(.cancelAction)
        .accessibilityIdentifier("setup-back")
      }
      Spacer()
      if saving {
        ProgressView().controlSize(.small)
      }
      Button {
        if step == .privacy { finish(choices) } else { advance(by: 1) }
      } label: {
        navigationLabel(step == .privacy ? "Finish" : "Next")
      }
      .buttonStyle(.borderedProminent)
      .keyboardShortcut(.defaultAction)
      .accessibilityIdentifier(step == .privacy ? "setup-finish" : "setup-next")
    }
    .buttonBorderShape(.capsule)
    .overlay {
      HStack(spacing: 6) {
        ForEach(Step.allCases, id: \.self) { page in
          Circle()
            .fill(page == step ? Color.accentColor : Color.secondary.opacity(0.25))
            .frame(width: 7, height: 7)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Step \(step.rawValue + 1) of \(Step.allCases.count)")
    }
  }

  private func navigationLabel(_ title: LocalizedStringKey) -> some View {
    Text(title)
      .frame(width: 56)
      .padding(.vertical, 6)
  }

  private func advance(by offset: Int) {
    guard let destination = Step(rawValue: step.rawValue + offset) else { return }
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
      step = destination
    }
  }

  private func finish(_ selection: SetupChoices) {
    guard !saving else { return }
    saving = true
    Task {
      defer { saving = false }
      do {
        try await onFinish(selection)
      } catch {
        failed = true
      }
    }
  }

  static func makeWindow(onFinish: @escaping (SetupChoices) async throws -> Void) -> NSWindow {
    let bounds = NSRect(x: 0, y: 0, width: 480, height: 424)
    let window = NSWindow(contentRect: bounds,
                          styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    window.title = AppLanguage.text("Set up Vellune")
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovableByWindowBackground = true
    window.isRestorable = false
    window.isReleasedWhenClosed = false
    window.setAccessibilityIdentifier("vellune-setup")
    // Retain AppKit's content view. A root NSHostingView can resize the
    // window during a step transition and repeatedly add the title bar height.
    let host = NSHostingView(rootView: SetupWizard(onFinish: onFinish))
    host.frame = bounds
    host.sizingOptions = []
    host.safeAreaRegions = []
    window.contentView?.addSubview(host)
    window.center()
    return window
  }
}

private struct PlacementPreview: View {
  let layout: PanelLayout
  let position: PanelPosition
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var alignment: Alignment {
    switch position {
    case .top: .top
    case .center: .center
    case .bottom: .bottom
    case .left: .leading
    case .right: .trailing
    }
  }

  var body: some View {
    RoundedRectangle(cornerRadius: 14)
      .fill(LinearGradient(colors: [.mint, .teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
      .frame(width: 178, height: 106)
      .overlay(alignment: alignment) {
        let vertical = layout == .vertical
        let stack = vertical ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
        stack {
          ForEach(0..<4) { _ in
            RoundedRectangle(cornerRadius: 4)
              .fill(Color.primary.opacity(0.34))
          }
        }
        .padding(5)
        .frame(width: vertical ? 60 : (position == .center ? 116 : 158),
               height: vertical ? (position == .center ? 78 : 88) : 34)
        .glassEffect(.regular, in: .rect(cornerRadius: 9))
        .padding(9)
      }
      .environment(\.layoutDirection, .leftToRight)
      .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: layout)
      .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: position)
  }
}
