import Foundation
import Testing
@testable import VelluneCore

@Test func appTabsMatchWholeBundleIDsWithoutChangingTypeMembership() throws {
  let dev = try #require(AppTab(name: "  Dev\n", applications: [
    "com.apple.dt.Xcode", " com.microsoft.VSCode ", "com.apple.dt.xcode", " "
  ]))
  #expect(dev.name == "Dev")
  #expect(dev.applications == ["com.apple.dt.Xcode", "com.microsoft.VSCode"])
  let tab = ClipCategory.applications(dev)
  #expect(tab.matches(.image, pinned: false, source: " COM.APPLE.DT.XCode\n"))
  #expect(tab.matches(.link, pinned: true, source: "com.microsoft.vscode"))
  #expect(!tab.matches(.text, pinned: false, source: "com.microsoft.VSCodeInsiders"))
  #expect(!tab.matches(.image, pinned: true, source: nil))
  #expect(!tab.matches(.text, pinned: false, source: " "))
  #expect(ClipCategory.images.matches(.image, pinned: false, source: "com.apple.dt.Xcode"))
  #expect(ClipCategory.all.matches(.link, pinned: true, source: "com.microsoft.vscode"))
  #expect(ClipCategory.pinned.matches(.link, pinned: true, source: "com.microsoft.vscode"))
  #expect(!CapturePolicy(applications: ["com.apple.dt.Xcode"], allowList: false)
    .permits(foreground: "com.apple.dt.Xcode", declared: nil))
}

@Test func invalidOrDuplicateTabsCannotShadowOtherFilters() throws {
  #expect(AppTab(name: " \n", applications: ["com.apple.dt.Xcode"]) == nil)
  #expect(AppTab(name: "Dev", applications: ["", "   "]) == nil)
  var settings = PanelTabs()
  let dev = try #require(AppTab(name: "Dev", applications: ["com.apple.dt.Xcode"]))
  let duplicate = try #require(AppTab(name: " dev ", applications: ["com.apple.Terminal"]))
  let savedDev = settings.save(dev)
  #expect(savedDev)
  let savedDuplicate = settings.save(duplicate)
  #expect(!savedDuplicate)
  #expect(settings.visible.last == .applications(dev))
}

@Test func tabSettingsSurviveEditingReorderingAndRemoval() throws {
  var settings = PanelTabs()
  let dev = try #require(AppTab(name: "Dev", applications: ["com.apple.dt.Xcode"]))
  let work = try #require(AppTab(name: "Work", applications: ["com.apple.dt.Xcode"]))
  let savedDev = settings.save(dev)
  #expect(savedDev)
  let savedWork = settings.save(work)
  #expect(savedWork)
  settings.setVisible(false, for: .images)
  settings.setVisible(false, for: .all)
  settings.move(.applications(dev), by: -1)
  let renamed = try #require(AppTab(id: dev.id, name: "Build", applications: ["com.apple.Terminal"]))
  let savedRenamed = settings.save(renamed)
  #expect(savedRenamed)
  let data = try JSONEncoder().encode(settings)
  var restored = try JSONDecoder().decode(PanelTabs.self, from: data)
  #expect(restored.visible == [.all, .text, .links, .files, .applications(renamed), .pinned, .applications(work)])
  #expect(restored.neighbor(of: .all, step: -1) == .applications(work))
  #expect(restored.neighbor(of: .applications(work), step: 1) == .all)
  #expect(restored.neighbor(of: .links, step: 1) == .files)
  restored.remove(renamed)
  restored.setVisible(true, for: .images)
  #expect(restored.visible == [.all, .text, .links, .images, .files, .pinned, .applications(work)])
  #expect(restored.neighbor(of: .applications(renamed), step: 1) == .all)
}
