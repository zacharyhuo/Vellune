import Defaults
import SwiftUI

struct HorizontalCardContent: View {
  @Environment(AppState.self) private var state
  @Default(.showApplicationIcons) private var showApplicationIcons
  @Default(.showHexColorSwatch) private var showColor
  let item: HistoryItemDecorator
  let kind: ClipKind

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 7) {
        if showApplicationIcons {
          AppImageView(appImage: item.applicationImage, size: CGSize(width: 24, height: 24))
        }
        Text(verbatim: item.sourceName).font(.body.weight(.semibold)).lineLimit(1)
        Spacer(minLength: 2)
        if item.isPinned {
          Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.tint)
        }
        Text(item.item.lastCopiedAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
          .lineLimit(1).font(.subheadline).foregroundStyle(.secondary)
          .help(Text(item.item.lastCopiedAt, format: .dateTime))
      }
      preview(kind)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
      HStack(spacing: 6) {
        Label(kind.label, systemImage: kind.symbol).foregroundStyle(.secondary)
        Spacer(minLength: 0)
        HistoryCardBadge(item: item)
      }
      .font(.subheadline.weight(.medium))
      .frame(height: 21)
    }
    .padding(14)
    .modifier(CardSurface(selected: item.isSelected))
  }

  @ViewBuilder private func preview(_ kind: ClipKind) -> some View {
    switch kind {
    case .image:
      ClipboardImage(item: item, maxPixelSize: 640)
    case .color where showColor:
      if let color = HistoryCard.color(item.title) {
        VStack(alignment: .leading, spacing: 8) {
          Text(verbatim: item.title).font(.system(.body, design: .monospaced))
          RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: color))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.12)) }
        }
      } else {
        textPreview
      }
    case .link:
      VStack(alignment: .leading, spacing: 6) {
        if let host = URL(string: item.title)?.host {
          Label {
            Text(verbatim: host).lineLimit(1).truncationMode(.middle)
          } icon: {
            Image(systemName: "globe")
          }
          .font(.headline).foregroundStyle(.tint)
        }
        textPreview
      }
    case .file:
      VStack(alignment: .leading, spacing: 6) {
        ForEach(Array(item.item.fileURLs.prefix(4).enumerated()), id: \.offset) { _, url in
          Label {
            Text(verbatim: url.lastPathComponent).lineLimit(1).truncationMode(.middle)
          } icon: {
            Image(systemName: "doc.fill").foregroundStyle(.secondary)
          }
        }
        if item.item.fileURLs.count > 4 {
          Text("+\(item.item.fileURLs.count - 4)").foregroundStyle(.secondary)
        }
      }
    default:
      textPreview
    }
  }

  private var textPreview: some View {
    Group {
      if let text = item.attributedTitle, !state.history.searchQuery.isEmpty {
        Text(text)
      } else {
        Text(verbatim: item.title.shortened(to: 600).removingScalarsUnsafeForTitleLayout())
      }
    }
    .font(.system(size: 15))
    .lineSpacing(3)
    .multilineTextAlignment(.leading)
    .lineLimit(12)
  }
}
