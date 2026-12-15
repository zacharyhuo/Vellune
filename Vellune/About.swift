import Cocoa

final class About {
  @objc
  func openAbout(_ sender: NSMenuItem?) {
    let credits = NSMutableAttributedString(string: "Vellune on GitHub  ·  Based on Maccy\nMIT License",
                                            attributes: [.foregroundColor: NSColor.labelColor])
    for (name, link) in [("Vellune on GitHub", "https://github.com/zacharyhuo/Vellune"),
                         ("Maccy", "https://github.com/p0deje/Maccy")] {
      credits.addAttribute(.link, value: link, range: (credits.string as NSString).range(of: name))
    }
    credits.setAlignment(.center, range: NSRange(location: 0, length: credits.length))
    NSApp.activate(ignoringOtherApps: true)
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
  }
}
