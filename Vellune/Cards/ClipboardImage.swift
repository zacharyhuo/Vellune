import ImageIO
import SwiftUI

/// Only the visible surface owns its downsampled pixels. The history keeps
/// the original bytes and small metadata, never a second full-size bitmap.
struct ClipboardImage: View {
  nonisolated struct Details: Sendable, Equatable {
    let width: Int
    let height: Int
    let bytes: Int
  }

  nonisolated struct Decoded: Sendable {
    let bitmap: CGImage
    let details: Details
  }

  let item: HistoryItemDecorator
  let maxPixelSize: Int
  @State private var thumbnail: CGImage?
  @State private var failed = false

  var body: some View {
    ZStack {
      Color.secondary.opacity(0.06)
      if let thumbnail {
        Image(decorative: thumbnail, scale: 1).resizable().scaledToFit()
      } else if failed {
        Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary)
      } else {
        ProgressView().controlSize(.small)
      }
    }
    .clipShape(.rect(cornerRadius: 10))
    .task(id: item.id) {
      guard thumbnail == nil, !failed else { return }
      guard let data = item.item.imageData else { failed = true; return }
      let result = await Self.decode(data, maxPixelSize: maxPixelSize)
      guard !Task.isCancelled else { return }
      thumbnail = result?.bitmap
      failed = result == nil
      if let details = result?.details, item.imageDetails != details { item.imageDetails = details }
    }
  }

  @concurrent
  static func decode(_ data: Data, maxPixelSize: Int) async -> Decoded? {
    guard !Task.isCancelled, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
    ]
    guard let bitmap = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    let details = Details(
      width: properties?[kCGImagePropertyPixelWidth] as? Int ?? bitmap.width,
      height: properties?[kCGImagePropertyPixelHeight] as? Int ?? bitmap.height,
      bytes: data.count
    )
    return Decoded(bitmap: bitmap, details: details)
  }
}
