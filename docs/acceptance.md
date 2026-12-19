# Building and testing Vellune

[简体中文](acceptance.zh-CN.md)

The Xcode project builds the app. The Swift package shares its policy, geometry, storage manifest and vault sources with the app so that they can also be tested on Linux. Apple platforms use CryptoKit. Linux tests use the corresponding Swift Crypto APIs.

## Reproduce the checks

On an Apple silicon Mac running macOS 27, select Xcode 27.1 or newer with the macOS SDK. Keep test machines free of real clipboard entries. Native tests change the general pasteboard, perform UI actions and create disposable Keychain entries. Use an isolated test user and close other clipboard managers. The app’s UI fixture uses synthetic records, isolated preferences and an in-memory store.

| Command | What runs |
| --- | --- |
| `swift test` | Placement, filtering, exclusions, expiration, Unicode, encrypted storage, fault injection and migration verification |
| `swift Scripts/check-localizations.swift` | Parse every string table and compare Simplified Chinese translations and format arguments with the English base |
| `Scripts/test-macos.sh` | Resolve the Xcode project, build test products, run VelluneTests |
| `Scripts/test-ui.sh` | Run the card-panel UI tests in a logged-in macOS session |
| `UI_SUITE=VelluneUITests/ClipboardUITests Scripts/test-ui.sh` | Test real pasteboard reads and writes, hotkeys, OCR and pin dragging on cards |
| `Scripts/package.sh` | Build Release for arm64, verify architecture, entitlements, signatures and bundled licenses, package with ditto and check SHA-256 |

The native job builds once and reuses the test products for the card interface and first launch. On a disposable account, XCUITest edits the shortcut, layout, position, encryption and login preferences, goes back, then chooses **Use Defaults**. It checks the default shortcut, centered panel and both switches in Settings. The live pasteboard suite runs in a separate macOS session to isolate global shortcuts and pasteboard changes. Only screenshots explicitly named by the fictional card fixtures are included in the screenshots artifact. Pull requests have read access to repository contents.

On a push, CI verifies the ZIP and signature on a fresh macOS 27 runner. XCUITest opens the packaged app, navigates the setup steps in Chinese, exits and completes setup in English with a custom shortcut, the top position and encrypted history. Only the setup window is captured for this test. It checks that an earlier copy is ignored and a new copy is recorded. Launch Services then reopens the same app without test flags to verify the native architecture, saved position and panel dismissal.

A pushed version tag creates a draft release after these checks pass. Publishing a draft, Developer ID signing and Apple notarization are separate distribution decisions.

## Measure encrypted history

On macOS, reproduce the CI storage check with the commands below. It uses synthetic data, CryptoKit and real temporary files. A memory store stands in for Keychain. The timings exclude Keychain, SwiftData and interface latency.

```sh
swiftc -O -whole-module-optimization -swift-version 6 -parse-as-library \
  Vellune/Core/HistoryVault.swift Scripts/measure-vault.swift -o /tmp/measure-vellune-vault
/tmp/measure-vellune-vault
```

The script uses 200 and 999 entries with one 1 MiB attachment per 20 records. For each data set it measures migration with verification, reopening, 300 edits and 300 redundant saves. Each edit must write exactly the changed object and index. An identical save must write nothing. Reopening must require one noninteractive key read for either history size. The script checks the reopened contents and verifies cleanup. Compare the median and 95th percentile on the same machine. CI enforces correctness without fixed timing thresholds.

## Hands-on acceptance

Use throwaway content, never a password or private file. In addition to the automated checks, run through the following before a signed release.

| Scenario | Expected result |
| --- | --- |
| First launch | On a new test account, go forward and back through all four steps. Verify that edits survive navigation and that closing setup and reopening the app discards them. Complete setup and check that the next launch goes straight to the menu bar. Upgrades preserve the existing store. |
| Login item | Enable launch at login, check the registration in System Settings and sign out and back in. Check that setup does not repeat. Turn the login item off in General. |
| Use Defaults | The moon icon in the menu bar and ⇧⌘C reveal a centered panel. Liquid Glass is enabled. Pause, timers, authentication, capture protection, batch actions and Type Text are off. |
| Shortcut recorder | Click different parts of the shortcut. Check that the whole value stays centered. Cancel with Esc. Clear and restore the shortcut with the glass button. |
| Preferences | Switch languages in setup and General. Choose a preset and a custom accent. Quit from General and relaunch to verify both choices. With a menu bar manager running, collapse and restore its icons. Check the icon and visibility preference after relaunch. |
| Details | Quickly cross a card, then hover for 0.5 seconds. Move into the window and test pin, edit, delete and copying recognized text. Verify unchanged list position, keyboard navigation, left and right preferences and fallback at screen edges. |
| Panel position | Center fades in both layouts. Horizontal slides from Top or Bottom. Vertical slides from Left or Right. Check opening and closing on adjacent displays and with Reduce Motion. Switch back and verify each position and size. A legacy side position falls back to horizontal Center. |
| Vertical list | Scroll through long history. Check both arrow keys, custom categories, search highlights, pin dragging, preview, batch order and the fixed controls. Hide the optional toolbar and verify the four actions remain. Esc clears the query before closing. |
| Card edges and colors | Scroll horizontally, then jump to the first and last cards with ⌘← and ⌘→ while search is closed. On each side, check 8 pt of clear space and a 6 pt fade. A fully visible card keeps its outline at 14 pt. Check that a single result is fully visible and that the color code appears above the swatch. |
| Horizontal tabs and search | Search starts as a circle. Drag the active tab to another label and check the filtered cards. Click the search button or press ⌘F. With room to spare, the tabs and four controls stay put. Shrink the window or add tabs with search closed. Labels should fit in full as padding decreases. At minimum padding, scroll the strip and switch tabs with ⌘[ and ⌘]. Escape collapses the field before it dismisses the panel. |
| Settings | Select each sidebar section in turn. Resize the window, check keyboard navigation, then check that toggles and fields are operable without stretching the window. |
| App groups | Name a new tab and choose two apps with + before saving. Test both sources, search within the tab, hide and reorder tabs, relaunch, edit and remove the group. Its items remain in All. Test an excluded source and verify no new copy is recorded. |
| Shortcuts | Assign new shortcuts to search, clearing, pause and Type Text. Check conflicts with numbered items. Relaunch and verify only the new keys work. Test both clear actions with the confirmation enabled. Restore defaults. |
| Size and accessibility | Drag width and height, reopen, reset size. Check small and external displays, light and dark modes, VoiceOver, Increase Contrast, Reduce Motion and Reduce Transparency. |
| Content | Copy text in two languages, emoji, a URL, a hex color, RTF, an image containing text and multiple Finder files. Inspect source app, time, category, OCR, preview and paste fidelity. |
| History | Test exact, fuzzy, regular expression and mixed search. Use ⌘1 after filtering. Edit a card. Pin cards, reorder them in All and Pinned, cancel a drag, relaunch and confirm the order. Clear once with pins retained and again including pins. |
| Ignored sources | Exclude TextEdit. Copy from it, then switch immediately to another app. Confirm no new record. Repeat in allowlist mode, with a concealed item and a regular expression. Pause and resume before the next poll. |
| Storage migration | Use short text, a large image and a pin. Enable Keychain, relaunch with the same signature, verify all items. Switch back and verify again. Deny a test build access in a disposable account. The app must not start recording to a new plain store. |
| Keychain at launch | With many test clips, rebuild with a different ad-hoc signature. Launch must not trigger a Keychain prompt. If access is required, choose **Unlock History…**. Cancel or deny and verify that no further prompt appears on its own. Retry, grant access, then edit and copy without further Keychain prompts. |
| Unlock | With either storage mode, turn on Touch ID and test success, cancel and Mac password fallback. Reopen, lock the screen, unlock and try a Shortcuts action. Dismissal must not authorize the next access. |
| Screen capture | Test the built-in screenshot tool and a ScreenCaptureKit recorder with fictional content. Record OS and capture tool versions. Treat visibility in clients that ignore AppKit restrictions as a known system limitation. |
| Retention | Set the system timer to 15 seconds. Replace content just before expiry. The new copy survives the first deadline. Enter a custom delay, cancel it and check the previous value. Confirm that shortening history retention warns before immediately deleting old unpinned entries. Check again after sleep. |
| Batch | Select in nonchronological order. Try each text separator, then two Finder files. Check cancel and the saved default action. |
| Accessibility | Skip permission in setup. Check search and copy, then try ⌥Return. Grant access to a trusted build. Check that the first request is never replayed. In a blank TextEdit document, try ⌥Return again and release Option. Verify one paste. |
| Type Text | Copy A, then B. Enable Type Text and send A with ⌃Return. Verify that ⌘V still pastes B. Interrupt longer multilingual text by switching apps and pressing a modifier. Check Secure Input. |
| Hardware | Check menu bar hotkey cycling with physical keys, launch at login, full-screen Spaces and an external display. Check how the native thumb follows a drag with Reduce Transparency disabled. |

Report the commit, system version, machine and the exact check performed. A passing test run is evidence for the checks it ran. Real biometrics, permissions and third-party capture behavior require a compatible Mac.
