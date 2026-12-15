import AppKit
import Defaults
import UserNotifications

enum Notifier {
  private static var center: UNUserNotificationCenter { .current() }

  static func authorize() {
    guard !AppDelegate.isTesting else { return }
    center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
  }

  static func redact() {
    guard !AppDelegate.isTesting else { return }
    center.removeAllPendingNotificationRequests()
    center.removeAllDeliveredNotifications()
  }

  static func notify(body: String?, sound: NSSound?) {
    guard !AppDelegate.isTesting, Defaults[.notificationsEnabled], let body else { return }
    Task {
      let settings = await center.notificationSettings()
      guard Defaults[.notificationsEnabled],
            settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

      // Re-evaluate privacy after awaiting the system, just before delivery.
      let showText = Defaults[.notificationPreviews] && HistoryAccess.permitsExternalPreview
      if settings.alertSetting == .enabled {
        let content = UNMutableNotificationContent()
        content.body = showText ? body : String(localized: "Clipboard updated")
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await center.add(request)
      }
      if settings.soundSetting == .enabled && Defaults[.notificationsEnabled] {
        sound?.play()
      }
    }
  }
}
