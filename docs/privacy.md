# What Vellune can protect

[简体中文](privacy.zh-CN.md)

Vellune runs in the macOS App Sandbox. It starts with a local SwiftData history, a limit of 200 unpinned items and both expiration timers off. It uses its own bundle identifier, `io.github.zacharyhuo.Vellune`. It does not import another clipboard manager’s preferences or history.

On a new installation Vellune waits for **Finish** or **Use Defaults** before it starts recording. Anything on the clipboard at that point stays out of history. If you select encryption, Vellune creates and verifies an empty encrypted store before accepting the first copy. A setup error leaves recording off. Closing setup discards the draft. macOS retains permissions granted in System Settings.

## Capture

The app watches the change counter of the general pasteboard. It checks the frontmost app, plus any app identifiers declared on the pasteboard. In **Settings → Ignore → Applications**, an excluded source takes precedence. In allowlist mode, the foreground source must be known and every supplied identifier must be on the list.

Vellune discards pending changes when an excluded application loses focus. A built-in exclusion marker or a match against an item's plain text excludes the whole copy, including any alternate representations in other items. Vellune checks for another pasteboard write before accepting the copy. Markers for concealed, transient and automatically generated content are always ignored.

macOS does not provide clipboard managers with a trusted, complete identity for the writer of every item. An app may write in the background, publish later or omit the source. Check the app shown on a card before using **Ignore copies from this app**. The action adds a normal exclusion, or removes that app from an enabled allowlist. Exclusions reduce exposure. They cannot guarantee that a secret will never be captured. Pause recording before handling sensitive data, or use the menu bar’s one-copy skip. Adding an exclusion does not delete existing history.

Release builds ignore temporary launch argument overrides for privacy, source filtering and clearing. They respect saved preferences and the system locale. This precaution cannot protect against software able to modify the account’s stored preferences or control the operating system.

App tabs filter existing history by its recorded source. Adding an app to a tab does not authorize capture. Tab names and the bundle identifiers you select are saved locally in preferences, outside the encrypted history. Removing a tab leaves the original entries intact.

## Local storage

By default, history is stored in a SwiftData database in the sandbox's Application Support directory. In a normal sandboxed installation the root is under `~/Library/Containers/io.github.zacharyhuo.Vellune/Data/Library/Application Support/Vellune/`. Preferences such as the app list, keyboard shortcuts, pin ordering and display choices use user defaults. They remain outside the encrypted history.

Enabling **Privacy → Encrypt history with the login Keychain** changes the storage backend.

- SwiftData runs in memory. The login Keychain holds a single randomly generated, nonsynchronizing 256-bit key for this history. Vellune reads it once on opening the store and keeps it in memory while the store is open. Editing and saving do not access Keychain.
- The index and individual records are encrypted in Application Support with AES-256-GCM. Each write uses a fresh nonce and authenticates the file name. Object names are random identifiers. File counts, sizes and modification times may be visible.
- Vellune writes changed objects before atomically replacing the encrypted index. It reclaims abandoned files only after a complete, authenticated load. A missing key, missing object or invalid authentication tag stops loading. It never silently starts an empty unencrypted history.
- Opening an encrypted store at launch requests no system UI. If macOS requires permission, recording stays paused. Choose **Unlock History…** to request access to the key once. Denying or canceling leaves recording paused until you explicitly retry.
- Changing modes pauses recording, stages a copy and reads it back before switching. The old store is retired after verification. If cleanup fails, Privacy shows a retry action. Existing backups, snapshots and data already exported to other apps cannot be erased by the switch.

Keychain access depends on the macOS account and application signing identity. A different build can require permission again or lose access entirely. Verify the identity before approving a prompt. For important pinned items, test with disposable content first. Keep the same trusted signature across upgrades. Removing the app can leave Keychain items behind. To remove the vault while retaining the app, clear all items including pins, disable Keychain storage and confirm that cleanup has completed.

Like any live clipboard manager, Vellune needs plaintext in memory to search, display and paste. Protection at rest does not cover a compromised session, malware with elevated privileges, accessibility clients, copies in other apps, the general pasteboard, OS-level Universal Clipboard or backups. Vellune never uploads clipboard history to a server.

### Reset an old preview

The earlier preview created a Keychain item for each record. This build does not import that format. Keep the original build and data if you need those clips. The app never resets them automatically.

To **permanently delete all clips and pins in that old encrypted history**, quit Vellune, then run `swift Scripts/reset-legacy-history.swift` from the repository root. Review the store identifier and type `DELETE` to confirm. The script checks the sandbox manifest, directory contents and Keychain account names. It refuses a plain store, the current encrypted format or a pending migration. It leaves preferences alone. Relaunch to choose storage again.

## Authentication, capture and notifications

Touch ID or the Mac account password can be required independently of storage. Vellune asks LocalAuthentication for each panel presentation, protected settings entry and Shortcuts access. A panel already open can lead directly to Settings. Recording continues in the background. Locking the screen or switching sessions dismisses protected views and cancels pending access. This setting controls access inside the app. It adds no biometric requirement to the Keychain items.

**Hide windows from screen capture when supported** asks AppKit to disable window sharing. Some capture paths, especially ScreenCaptureKit, ignore this request. Close sensitive windows before sharing or recording. Do not rely on a specific screenshot utility continuing to honor the flag across macOS releases.

Notifications are off by default. Clipboard text in notifications and the menu bar is opt-in and suppressed while any of the above privacy modes is active. Previously shared text, notifications already seen, and screenshots held by another app cannot be recalled.

## Timers and deletion

Both timers accept presets or a custom number of seconds. The system timer starts with an eligible copy observed during this run. It clears only if the pasteboard still has the recorded change counter when the timer fires. Quitting stops the timer. Ignored or paused copies are outside this feature. Vellune cannot guarantee precise erasure while the Mac sleeps. It checks again on wake.

History expiration uses each item's last copy time and skips pins. It also applies to existing entries. If a shorter limit would already expire some entries, Vellune asks before applying it. The separate **Advanced** options control clearing on quit and whether clearing history should clear the current system clipboard. The normal trash action keeps pins. Hold Shift to include them. A normal database deletion is not a forensic wipe.

## Permissions and networking

- Ordinary search and copy work without Accessibility. Direct paste and **Type Text** require permission to post keyboard events. You can grant it during setup or in **Settings → Panel**. After granting access, select the destination again and repeat the action. Vellune does not install a global keystroke recorder. Type Text targets the previous app and stops on an app switch, modifier press or Secure Input. It checks the app identity. Focus can still move between fields inside the same app. Verify the receiving window before using it. It handles up to 4,096 grapheme clusters and rejects unsupported control characters or oversized clusters.
- A batch writes one pasteboard change. A receiving app may read only the first item of a mixed selection. Typing and pasting are explicit exports. The receiving application controls how the content is handled.
- A Shortcuts request to get an item hands data to that shortcut. Exported files and values may survive beyond the original entry. Review the actions in a shortcut before running it.
- Link previews use the URL text. HTML preview extracts text locally without loading a web page. Vision performs image recognition locally. No accounts, analytics SDKs or tracking pixels are used.
- A manual update check or an enabled automatic check contacts the public GitHub releases API. Automatic checks run at launch at most daily after a successful check. GitHub receives ordinary network metadata such as the IP address. Vellune sends no history, search queries, app list or clipboard-derived URL in that request. The Releases page opens only on request.

## Reporting a problem

Use a private channel with the repository maintainer for security reports. Include the Vellune build, macOS version and steps with fictional test data. Avoid attaching real clipboard contents, the Keychain, history files or unredacted system logs.
