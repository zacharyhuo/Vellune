import Defaults
import SwiftUI

final class FloatingPanel: NSPanel, NSWindowDelegate {
  private let motion = PanelMotion()
  private var finishClose: Task<Void, Never>?
  private var requestedOpen: Task<Void, Never>?
  private var placement: PanelPlacement
  private var animate: Bool { !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  private(set) var isPresented = false
  var statusBarButton: NSStatusBarButton?
  let onClose: () -> Void

  init(
    identifier: String = "",
    statusBarButton: NSStatusBarButton? = nil,
    onClose: @escaping () -> Void,
    view: () -> ContentView
  ) {
    self.onClose = onClose
    let initialPlacement = PanelPlacement.current
    self.placement = initialPlacement

    super.init(
        contentRect: NSRect(origin: .zero, size: initialPlacement.defaultSize),
        styleMask: [.nonactivatingPanel, .resizable, .closable, .fullSizeContentView],
        backing: .buffered,
        defer: false
    )

    self.statusBarButton = statusBarButton
    self.identifier = NSUserInterfaceItemIdentifier(identifier)

    isReleasedWhenClosed = false
    isOpaque = false
    delegate = self

    animationBehavior = .none
    isFloatingPanel = true
    level = .statusBar
    collectionBehavior = [.auxiliary, .stationary, .moveToActiveSpace, .fullScreenAuxiliary]
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    isMovableByWindowBackground = true
    hidesOnDeactivate = false
    backgroundColor = .clear
    titlebarSeparatorStyle = .none

    // Hide all traffic light buttons
    standardWindowButton(.closeButton)?.isHidden = true
    standardWindowButton(.miniaturizeButton)?.isHidden = true
    standardWindowButton(.zoomButton)?.isHidden = true

    let host = NSHostingView(rootView: FloatingPanelRootView(content: view(), motion: motion))
    host.sizingOptions = []
    contentView = host
    applyRoundedCorners()
  }

  private func applyRoundedCorners() {
    for view in [contentView, contentView?.superview].compactMap({ $0 }) {
      view.wantsLayer = true
      view.layer?.cornerRadius = 24
      view.layer?.cornerCurve = .continuous
      view.layer?.masksToBounds = true
    }
  }

  func toggle(fromStatusItem: Bool = false) {
    if isPresented || requestedOpen != nil {
      close()
    } else {
      open(fromStatusItem: fromStatusItem)
    }
  }

  func open(fromStatusItem: Bool = false) {
    guard !isPresented, requestedOpen == nil, Storage.shared.canCapture else {
      if !isPresented { onClose() }
      return
    }
    UserTyping.shared.noteDestination()
    if Defaults[.unlockWithTouchID] {
      requestedOpen = Task { [weak self] in
        let authenticated = await HistoryAccess.shared.authenticate()
        guard let self, !Task.isCancelled else { return }
        self.requestedOpen = nil
        guard authenticated, Storage.shared.canCapture else {
          self.onClose()
          return
        }
        AppState.shared.popup.didUnlock()
        self.present(fromStatusItem: fromStatusItem)
      }
    } else {
      present(fromStatusItem: fromStatusItem)
    }
  }

  private func present(fromStatusItem: Bool) {
    if finishClose != nil { dismissImmediately() }
    guard let screen = NSScreen.forPopup ?? NSScreen.screens.first else {
      onClose()
      return
    }
    placement = .current
    ignoresMouseEvents = false
    HistoryAccess.shared.protect(self)
    let target = placement.frame(in: screen.visibleFrame, preferred: Defaults[placement.sizePreference])
    setFrame(target, display: false)
    motion.offset = placement.hiddenOffset(for: target.size)
    motion.shown = !animate
    hasShadow = !animate
    isPresented = true
    orderFrontRegardless()
    makeKey()
    if animate {
      DispatchQueue.main.async { [weak self] in
        guard let self, self.isPresented else { return }
        withAnimation(.easeOut(duration: 0.19)) { self.motion.shown = true }
        self.hasShadow = true
      }
    }
    if fromStatusItem {
      DispatchQueue.main.async { [weak self] in
        guard let self, self.isPresented else { return }
        self.statusBarButton?.isHighlighted = true
      }
    }
  }

  func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
    let visible = screen?.visibleFrame ?? NSScreen.forPopup?.visibleFrame ?? frame
    return placement.frame(in: visible, preferred: frameSize, inset: 0).size
  }

  func windowWillStartLiveResize(_ notification: Notification) {
    AppState.shared.preview.cancelAutoOpen()
  }

  func windowDidEndLiveResize(_ notification: Notification) {
    AppState.shared.preview.startAutoOpen()
    Defaults[placement.sizePreference] = frame.size
    motion.offset = placement.hiddenOffset(for: frame.size)
  }

  func windowDidBecomeKey(_ notification: Notification) {
    AppState.shared.preview.enableAutoOpen()

    if AppState.shared.navigator.leadHistoryItem != nil {
      AppState.shared.preview.startAutoOpen()
    }
  }

  func windowDidResignKey(_ notification: Notification) {
    AppState.shared.preview.disableAutoOpen()
  }

  // Close automatically when out of focus, e.g. outside click.
  override func resignKey() {
    super.resignKey()
    // Don't hide while a modal interaction from this panel is active.
    if isPresented && NSApp.alertWindow == nil && !AppState.shared.suppressPopupAutoClose {
      close()
    }
  }

  override func close() {
    dismiss(animated: animate && !Defaults[.unlockWithTouchID])
  }

  func dismissImmediately() { dismiss(animated: false) }

  private func dismiss(animated: Bool) {
    if requestedOpen != nil {
      requestedOpen?.cancel()
      requestedOpen = nil
      HistoryAccess.shared.cancel()
      onClose()
    }
    guard isPresented else {
      if !animated && finishClose != nil {
        finishClose?.cancel()
        finishClose = nil
        closeWindow()
      }
      return
    }
    isPresented = false
    ignoresMouseEvents = true
    let appState = AppState.shared
    appState.preview.disableAutoOpen()
    if animated {
      hasShadow = false
      withAnimation(.easeIn(duration: 0.13)) { motion.shown = false }
      finishClose = Task { [weak self] in
        try? await Task.sleep(for: .milliseconds(145))
        guard let self, !Task.isCancelled, !self.isPresented else { return }
        self.finishClose = nil
        self.closeWindow()
      }
    } else {
      closeWindow()
    }
    statusBarButton?.isHighlighted = false
    onClose()
  }

  private func closeWindow() {
    if let sheet = attachedSheet { endSheet(sheet, returnCode: .cancel) }
    super.close()
    let appState = AppState.shared
    appState.preview.reset()
    appState.pendingClear = nil
    appState.isEditingItem = false
    appState.searchExpanded = false
    appState.navigator.draggedPins.removeAll()
    appState.navigator.isManualMultiSelect = false
    appState.history.resetFilters()
    appState.navigator.select()
  }

  /// Traditional wheels only report vertical ticks. Translate them over
  /// the horizontal history strip without intercepting trackpad gestures,
  /// modified scrolling or events in another window.
  override func sendEvent(_ event: NSEvent) {
    if placement.layout == .horizontal, event.type == .scrollWheel,
       !event.hasPreciseScrollingDeltas, event.scrollingDeltaX == 0, event.scrollingDeltaY != 0,
       event.modifierFlags.isDisjoint(with: [.shift, .control, .command, .option]),
       let contentView, let hit = contentView.hitTest(contentView.convert(event.locationInWindow, from: nil)),
       let scroll = (hit as? NSScrollView) ?? hit.enclosingScrollView, let document = scroll.documentView {
      let clip = scroll.contentView
      if document.frame.width > clip.bounds.width && document.frame.height <= clip.bounds.height + 1 {
        var proposed = clip.bounds
        proposed.origin.x -= event.scrollingDeltaY * 48
        clip.scroll(to: clip.constrainBoundsRect(proposed).origin)
        scroll.reflectScrolledClipView(clip)
        return
      }
    }
    super.sendEvent(event)
  }

  // Allow text inputs inside the panel to receive focus.
  override var canBecomeKey: Bool {
    return true
  }
}

@Observable
private final class PanelMotion {
  var shown = true
  var offset: CGSize = .zero
}

private struct FloatingPanelRootView<Content: View>: View {
  let content: Content
  let motion: PanelMotion

  var body: some View {
    content
      // The safe area is ignored because the title bar still interferes with the geometry
      .ignoresSafeArea()
      .offset(motion.shown ? .zero : motion.offset)
      .opacity(motion.shown ? 1 : 0)
      .clipped()
  }
}
