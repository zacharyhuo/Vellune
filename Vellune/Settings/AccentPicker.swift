import Defaults
import SwiftUI

nonisolated enum Accent: String, CaseIterable, Defaults.Serializable {
  case vellune, blue, purple, pink, red, orange, yellow, green, graphite, custom
}

extension Accent {
  // Use adaptive system colors and keep the original light/dark/high-contrast asset.
  var preset: (name: LocalizedStringKey, color: Color)? {
    switch self {
    case .vellune: ("Vellune teal", .accentColor)
    case .blue: ("Blue", .blue)
    case .purple: ("Purple", .purple)
    case .pink: ("Pink", .pink)
    case .red: ("Red", .red)
    case .orange: ("Orange", .orange)
    case .yellow: ("Yellow", .yellow)
    case .green: ("Green", .green)
    case .graphite: ("Graphite", .gray)
    case .custom: nil
    }
  }
}

struct AppAppearance: ViewModifier {
  @Default(.appLanguage) private var language
  @Default(.accent) private var accent
  @Default(.customAccent) private var custom

  func body(content: Content) -> some View {
    content
      // Rebuild AppKit-backed labels only when the language changes.
      .id(language)
      .environment(\.locale, language.locale)
      .tint(accent.preset?.color ?? custom)
  }
}

struct AccentPicker: View {
  @Default(.accent) private var selection
  @Default(.customAccent) private var custom

  var body: some View {
    LabeledContent("Accent color") {
      HStack(spacing: 6) {
        ForEach(Accent.allCases, id: \.self) { choice in
          Group {
            if let preset = choice.preset {
              Button {
                selection = choice
              } label: {
                Circle().fill(preset.color).frame(width: 17, height: 17)
                  .frame(width: 23, height: 23)
                  .contentShape(Circle())
              }
              .buttonStyle(.plain)
              .help(Text(preset.name))
              .accessibilityLabel(Text(preset.name))
            } else {
              ColorPicker("Custom color", selection: Binding(
                get: { custom },
                set: { custom = $0; selection = .custom }
              ), supportsOpacity: false)
              .labelsHidden()
              .frame(width: 23, height: 23)
              .clipShape(Circle())
              .overlay {
                Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                              center: .center))
                  .overlay { Circle().fill(custom).padding(3) }
                  .allowsHitTesting(false)
              }
              .help(Text("Custom color"))
            }
          }
          .overlay {
            if selection == choice {
              Circle().strokeBorder(.primary.opacity(0.8), lineWidth: 1.5).allowsHitTesting(false)
            }
          }
          .accessibilityIdentifier("accent-" + choice.rawValue)
          .accessibilityAddTraits(selection == choice ? .isSelected : [])
        }
      }
    }
  }
}
