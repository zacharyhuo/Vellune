import Defaults
import SwiftUI

/// Keep the identifying content, source and shortcut on stable columns as
/// rows enter and leave the viewport. Full content belongs in the inspector.
struct VerticalCardContent: View {
  static let height: CGFloat = 76

  @Environment(AppState.self) private var state
  @Default(.showApplicationIcons) private var showApplicationIcons
  @Default(.showHexColorSwatch) private var showColor
  let item: HistoryItemDecorator
  let kind: ClipKind

  var body: some View {
    HStack(spacing: 11) {
      thumbnail
        .frame(width: 44, height: 44)
        .help(Text(kind.label))
      VStack(alignment: .leading, spacing: 5) {
        summary
          .font(.system(size: 14, weight: .medium))
          .multilineTextAlignment(.leading)
          .lineLimit(2)
        source
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      VStack(spacing: 6) {
        if item.isPinned {
          Image(systemName: "pin.fill").foregroundStyle(.tint)
        }
        HistoryCardBadge(item: item)
      }
      .font(.subheadline.weight(.medium))
      .fixedSize()
    }
    .padding(.horizontal, 13)
    .frame(height: Self.height)
    .modifier(CardSurface(selected: item.isSelected, cornerRadius: 14))
  }

  @ViewBuilder private var thumbnail: some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    switch kind {
    case .image:
      ClipboardImage(item: item, maxPixelSize: 112)
    case .color where showColor:
      if let color = HistoryCard.color(item.title) {
        shape.fill(Color(nsColor: color))
          .overlay { shape.strokeBorder(.primary.opacity(0.14)) }
      } else {
        Image(systemName: kind.symbol).foregroundStyle(.secondary)
      }
    default:
      let tint: Color = switch kind {
      case .link: .blue
      case .file: .orange
      case .color: .purple
      default: .secondary
      }
      shape.fill(tint.opacity(0.12))
        .overlay {
          Image(systemName: kind.symbol)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(tint)
        }
    }
  }

  @ViewBuilder private var summary: some View {
    if let highlighted = item.attributedTitle, !state.history.searchQuery.isEmpty, !item.title.isEmpty {
      Text(highlighted)
    } else {
      switch kind {
      case .file:
        let files = item.item.fileURLs
        if let first = files.first {
          HStack(spacing: 5) {
            Text(verbatim: first.lastPathComponent.removingScalarsUnsafeForTitleLayout())
              .lineLimit(1).truncationMode(.middle)
            if files.count > 1 {
              Text("+\(files.count - 1)").font(.callout).foregroundStyle(.secondary).fixedSize()
            }
          }
        }
      case .link:
        VStack(alignment: .leading, spacing: 1) {
          if let host = URL(string: item.title)?.host {
            Text(verbatim: host).lineLimit(1).truncationMode(.middle)
          }
          Text(verbatim: item.title).font(.callout).foregroundStyle(.secondary).lineLimit(1)
        }
      case .color:
        Text(verbatim: item.title).monospaced()
      case .image:
        VStack(alignment: .leading, spacing: 1) {
          if item.title.isEmpty {
            Text("Image")
          } else {
            Text(verbatim: excerpt).lineLimit(1)
          }
          if let size = item.imageDetails {
            Text(verbatim: "\(size.width) × \(size.height) px")
              .font(.callout).foregroundStyle(.secondary)
          }
        }
      case .text:
        Text(verbatim: excerpt)
      }
    }
  }

  private var excerpt: String {
    item.title.shortened(to: 240).removingScalarsUnsafeForTitleLayout()
      .split(whereSeparator: \.isNewline).joined(separator: " ")
  }

  private var source: some View {
    HStack(spacing: 5) {
      if showApplicationIcons {
        AppImageView(appImage: item.applicationImage, size: CGSize(width: 15, height: 15))
      }
      Text(verbatim: item.sourceName)
      Text(verbatim: "·")
      Text(item.item.lastCopiedAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
        .help(Text(item.item.lastCopiedAt, format: .dateTime))
        .layoutPriority(1)
    }
    .font(.caption)
    .foregroundStyle(.secondary)
    .lineLimit(1)
  }
}
