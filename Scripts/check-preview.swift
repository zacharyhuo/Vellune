// Run only on disposable macOS CI machines. Launch the actual packaged app,
// without fixture flags, accessibility authorization or screen recording.
import AppKit
import CoreGraphics

let arguments = CommandLine.arguments
guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted", arguments.count == 2 else {
  fatalError("This check requires a fresh GitHub-hosted macOS session.")
}

let url = URL(fileURLWithPath: arguments[1]).standardizedFileURL.resolvingSymlinksInPath()
let bundleID = "io.github.zacharyhuo.Vellune"
func runningApp() -> NSRunningApplication? {
  NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
    $0.bundleURL?.standardizedFileURL.resolvingSymlinksInPath().path == url.path && !$0.isTerminated
  }
}

func waitFor(_ check: () -> Bool) -> Bool {
  let limit = Date.now.addingTimeInterval(15)
  repeat {
    RunLoop.current.run(until: .now.addingTimeInterval(0.15))
    if check() { return true }
  } while Date.now < limit
  return false
}

func openPreview() throws {
  let command = Process()
  command.executableURL = URL(fileURLWithPath: "/usr/bin/open")
  command.arguments = [url.path]
  try command.run()
  guard waitFor({ !command.isRunning }) else {
    command.terminate()
    fatalError("Launch Services did not finish opening the app")
  }
  guard command.terminationStatus == 0 else { fatalError("Launch Services rejected the app") }
}

// Window Server exposes geometry without accessing window pixels or titles.
// Disregard the menu bar item and any unrelated windows.
func windowFrames(pid: pid_t, includeHidden: Bool = false) -> [CGRect] {
  let options: CGWindowListOption = includeHidden ? [.optionAll] : [.optionOnScreenOnly, .excludeDesktopElements]
  let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID)
  guard let windows = info as? [[String: Any]] else { return [] }
  return windows.compactMap { window in
    guard (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
          let bounds = window[kCGWindowBounds as String] as? [String: Any] else { return nil }
    return CGRect(dictionaryRepresentation: bounds as CFDictionary)
  }
}

guard let display = NSScreen.main ?? NSScreen.screens.first else { fatalError("No test display") }
let visible = display.visibleFrame
// SetupWizardUITests chose Top. Verify the choice survives quitting the
// packaged app and relaunching it via Launch Services without test arguments.
let expectedWidth = min(1140, max(380, visible.width - 24), visible.width)
let expectedHeight = min(322, max(270, visible.height - 24), visible.height)
let expectedTop = display.frame.maxY - visible.maxY + 12
func showsPanel(pid: pid_t) -> Bool {
  windowFrames(pid: pid).contains {
    abs($0.width - expectedWidth) <= 2 && abs($0.height - expectedHeight) <= 2 &&
      abs($0.minY - expectedTop) <= 2
  }
}

guard runningApp() == nil else { fatalError("A preview is already running") }
let pasteboard = NSPasteboard.general
pasteboard.clearContents()
defer { pasteboard.clearContents() }
try openPreview()
guard waitFor({ runningApp()?.isFinishedLaunching == true }), let app = runningApp() else {
  fatalError("Preview did not finish launching")
}
defer { if !app.isTerminated { app.terminate() } }
let nativeCPU: Int32 = CPU_TYPE_ARM64
guard app.executableArchitecture == nativeCPU else { fatalError("Preview did not run natively") }
print("Release launched with native CPU \(nativeCPU) on \(ProcessInfo.processInfo.operatingSystemVersionString)")
RunLoop.current.run(until: .now.addingTimeInterval(1.5))
pasteboard.clearContents()
guard pasteboard.setString("Vellune preview — native panel", forType: .string) else {
  fatalError("The disposable test pasteboard was unavailable")
}
RunLoop.current.run(until: .now.addingTimeInterval(1.0))
try openPreview()
guard waitFor({ showsPanel(pid: app.processIdentifier) }) else {
  let frames = windowFrames(pid: app.processIdentifier, includeHidden: true)
  fatalError("Expected \(expectedWidth) × \(expectedHeight) on \(visible). Vellune frames including hidden windows: \(frames), active: \(app.isActive), hidden: \(app.isHidden), exited: \(app.isTerminated)")
}
RunLoop.current.run(until: .now.addingTimeInterval(0.45))
try openPreview()
guard waitFor({ !showsPanel(pid: app.processIdentifier) }), !app.isTerminated else {
  fatalError("The configured card panel did not dismiss normally")
}
guard app.terminate(), waitFor({ app.isTerminated }) else { fatalError("Preview did not quit normally") }
print("Packaged Vellune opened and dismissed the configured top \(expectedWidth) × \(expectedHeight) panel, then quit.")
