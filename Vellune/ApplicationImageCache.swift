import Foundation

final class ApplicationImageCache {
  static let shared = ApplicationImageCache()

  private let fallback = ApplicationImage(bundleIdentifier: nil)
  private let cache = NSCache<NSString, ApplicationImage>()

  private init() {
    cache.countLimit = 128
  }

  func getImage(item: HistoryItem) -> ApplicationImage {
    let identifier = item.universalClipboard ? "com.apple.finder.Open-iCloudDrive" : item.application
    guard let identifier, !identifier.isEmpty else { return fallback }
    let key = identifier as NSString
    if let image = cache.object(forKey: key) { return image }
    let image = ApplicationImage(bundleIdentifier: identifier)
    cache.setObject(image, forKey: key)
    return image
  }
}
