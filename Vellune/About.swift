import Cocoa

final class About {
  @objc
  func openAbout(_ sender: NSMenuItem?) {
    let basedOn = String(localized: "Based on Maccy")
    let notices = String(localized: "Third-party notices")
    let credits = NSMutableAttributedString(
      string: "GitHub  ·  \(basedOn)\nMIT License  ·  \(notices)",
      attributes: [.foregroundColor: NSColor.labelColor]
    )
    for (name, link) in [("GitHub", "https://github.com/zacharyhuo/Vellune"),
                         ("Maccy", "https://github.com/p0deje/Maccy")] {
      credits.addAttribute(.link, value: link, range: (credits.string as NSString).range(of: name))
    }
    for (name, file) in [("MIT License", "LICENSE"), (notices, "THIRD_PARTY_NOTICES.txt")] {
      if let url = Bundle.main.url(forResource: file, withExtension: nil) {
        credits.addAttribute(.link, value: url, range: (credits.string as NSString).range(of: name))
      }
    }
    credits.setAlignment(.center, range: NSRange(location: 0, length: credits.length))
    NSApp.activate()
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
  }
}
