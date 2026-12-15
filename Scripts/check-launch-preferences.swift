import Foundation

// This process has its own defaults domain. Check the platform's actual
// launch-argument handling, including the precedence over registered defaults.
@main
struct CheckLaunchPreferences {
  static func main() {
    let defaults = UserDefaults.standard
    defaults.register(defaults: [
      "unlockWithTouchID": true, "showRecentCopyInMenuBar": false, "historyExpiry": 0
    ])
    precondition(!defaults.bool(forKey: "unlockWithTouchID"))
    precondition(defaults.bool(forKey: "showRecentCopyInMenuBar"))
    precondition(defaults.integer(forKey: "historyExpiry") == 12)
    LaunchPreferences.protect(defaults)
    precondition(defaults.bool(forKey: "unlockWithTouchID"))
    precondition(!defaults.bool(forKey: "showRecentCopyInMenuBar"))
    precondition(defaults.integer(forKey: "historyExpiry") == 0)
    precondition(defaults.string(forKey: "AppleLocale") == "zh_CN")
    print("Launch arguments preserved locale and respected saved privacy settings.")
  }
}
