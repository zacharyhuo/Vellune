import Defaults
import SwiftUI

struct InspectorView: View {
  @Environment(AppState.self) private var state
  @Environment(\.accessibilityReduceTransparency) private var reduced
  @Default(.glassEnabled) private var glass

  var body: some View {
    Group {
      if let item = state.navigator.leadHistoryItem {
        VStack(spacing: 10) {
          ToolbarView(item: item)
          PreviewItemView(item: item)
        }
        .id(item.id)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background {
      let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
      if glass && !reduced {
        Color.clear.glassEffect(.regular, in: shape)
      } else {
        shape.fill(Color(nsColor: .windowBackgroundColor))
      }
    }
    .contentShape(Rectangle())
    .onHover { state.preview.hoverPreview($0) }
  }
}

struct PreviewItemView: View {
  let item: HistoryItemDecorator

  var body: some View {
    GeometryReader { bounds in
      let compact = bounds.size.height < 180
      let layout = compact ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 10))
      layout {
        content
          .frame(maxWidth: compact ? bounds.size.width / 3 : .infinity,
                 maxHeight: .infinity, alignment: .topLeading)
        Divider()
        ViewThatFits(in: .vertical) {
          metadata.fixedSize(horizontal: false, vertical: true)
          ScrollView { metadata }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder private var content: some View {
    if item.hasImage {
      ClipboardImage(item: item, maxPixelSize: 1536)
    } else if item.previewText.byteCount >= 1_000 {
      LargeTextView(text: item.previewText.string)
    } else {
      ScrollView {
        Text(verbatim: item.previewText.string)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }

  private var metadata: some View {
    Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
      if (item.hasImage || item.hasFileURLs) && !item.title.isEmpty {
        GridRow {
          Text("Alias", tableName: "PinsSettings")
          Text(verbatim: item.title)
        }
      }
      if let application = item.application {
        GridRow {
          Text("Application", tableName: "PreviewItemView")
          HStack(spacing: 4) {
            AppImageView(appImage: item.applicationImage, size: CGSize(width: 15, height: 15))
            Text(verbatim: application)
          }
        }
      }
      if let details = item.imageDetails {
        GridRow {
          Text("Dimensions", tableName: "PreviewItemView")
          Text(verbatim: "\(details.width) × \(details.height)")
        }
        GridRow {
          Text("Size", tableName: "PreviewItemView")
          Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(details.bytes), countStyle: .file))
        }
      }
      GridRow {
        Text("FirstCopyTime", tableName: "PreviewItemView")
        Text(item.item.firstCopiedAt, format: .dateTime.year().month().day().hour().minute())
      }
      GridRow {
        Text("LastCopyTime", tableName: "PreviewItemView")
        Text(item.item.lastCopiedAt, format: .dateTime.year().month().day().hour().minute())
      }
      GridRow {
        Text("NumberOfCopies", tableName: "PreviewItemView")
        Text(item.item.numberOfCopies, format: .number)
      }
    }
    .font(.callout)
    .foregroundStyle(.secondary)
    .lineLimit(1)
  }
}
