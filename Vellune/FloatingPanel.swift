import Defaults
import SwiftUI

// An NSPanel subclass that implements floating panel traits.
// https://stackoverflow.com/questions/46023769/how-to-show-a-window-without-stealing-focus-on-macos
final class FloatingPanel: NSPanel, NSWindowDelegate {
  private let motion = PanelMotion()
  private var finishClose: Task<Void, Never>?
  private var requestedOpen: Task<Void, Never>?
  private var cards = false
  private var placement: PanelPlacement = .center
  private var animate: Bool { cards && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  var isPresented: Bool = false
  var statusBarButton: NSStatusBarButton?
  let onClose: () -> Void

  override var isMovable: Bool {
    get { cards || Defaults[.popupPosition] != .statusItem }
    set {}
  }

  init(
    contentRect: NSRect,
    identifier: String = "",
    statusBarButton: NSStatusBarButton? = nil,
    onClose: @escaping () -> Void,
    view: () -> ContentView
  ) {
    self.onClose = onClose

    super.init(
        contentRect: contentRect,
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
    // TODO: Automatically detect Chrome autofill that uses window layer 999 and set to screenSaver (1000). See #1403.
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

    let host = NSHostingView(
      rootView: FloatingPanelRootView(
        content: view(),
        motion: motion,
        onWindowDragEnded: { [weak self] in
          self?.saveWindowPosition()
        }
      )
    )
    host.sizingOptions = []
    contentView = host
    applyRoundedCorners()
  }

  private func applyRoundedCorners() {
    let radius: CGFloat = cards ? 24 : Popup.cornerRadius + Popup.horizontalPadding

    for view in [contentView, contentView?.superview].compactMap({ $0 }) {
      view.wantsLayer = true
      view.layer?.cornerRadius = radius
      view.layer?.cornerCurve = .continuous
      view.layer?.masksToBounds = true
    }
  }

  func toggle(height: CGFloat, at popupPosition: PopupPosition = Defaults[.popupPosition]) {
    if isPresented || requestedOpen != nil {
      close()
    } else {
      open(height: height, at: popupPosition)
    }
  }

  func open(height: CGFloat, at popupPosition: PopupPosition = Defaults[.popupPosition]) {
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
        self.present(height: height, at: popupPosition)
      }
    } else {
      present(height: height, at: popupPosition)
    }
  }

  private func present(height: CGFloat, at popupPosition: PopupPosition) {
    finishClose?.cancel()
    finishClose = nil
    cards = Defaults[.useCards]
    placement = Defaults[.placement]
    ignoresMouseEvents = false
    applyRoundedCorners()
    HistoryAccess.shared.protect(self)
    if cards, let screen = NSScreen.forPopup ?? NSScreen.screens.first {
      let target = placement.frame(in: screen.visibleFrame, preferred: Defaults[placement.sizePreference])
      setFrame(target, display: false)
      motion.offset = placement.hiddenOffset(for: target.size)
    } else {
      let size = Defaults[.windowSize]
      let finalHeight = max(min(height, size.height), AppState.shared.popup.minimumHeight)
      setContentSize(NSSize(width: size.width, height: finalHeight))
      setFrameOrigin(popupPosition.origin(size: frame.size, statusBarButton: statusBarButton))
      motion.offset = .zero
    }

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
    if popupPosition == .statusItem {
      DispatchQueue.main.async { [weak self] in
        guard let self, self.isPresented else { return }
        self.statusBarButton?.isHighlighted = true
      }
    }
  }

  func verticallyResize(to newHeight: CGFloat) {
    guard !cards, !Defaults[.useCards] else { return }
    var newSize = frame.size
    newSize.height = newHeight
    var newOrigin = frame.origin
    newOrigin.y += (frame.height - newSize.height)

    NSAnimationContext.runAnimationGroup { (context) in
      context.duration = 0.2
      animator().setFrame(NSRect(origin: newOrigin, size: newSize), display: true)
    }
  }

  func determinePreviewPlacement() {
    guard !cards else { return }
    let preview = AppState.shared.preview
    guard !preview.state.isOpen else { return }
    let newSize = preview.computeSizeWithPreview(frame.size, state: .open)
    preview.placement = preview.computePlacement(window: self, for: newSize)
  }

  func saveWindowPosition() {
    guard !cards else { return }
    if let screenFrame = screen?.visibleFrame {
      // Only store the size of the window without the preview
      let width = AppState.shared.preview.contentWidth

      let anchorX = frame.minX + width / 2 - screenFrame.minX
      let anchorY = frame.maxY - screenFrame.minY
      Defaults[.windowPosition] = NSPoint(x: anchorX / screenFrame.width, y: anchorY / screenFrame.height)
    }
  }

  func saveWindowFrame(frame: NSRect) {
    Defaults[.windowSize] = frame.size
    saveWindowPosition()
  }

  func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
    if cards {
      let screen = screen?.visibleFrame ?? NSScreen.forPopup?.visibleFrame ?? frame
      return placement.frame(in: screen, preferred: frameSize, inset: 0).size
    }
    let preview = AppState.shared.preview

    if inLiveResize && preview.resizingMode == .none {
      let screenPoint = NSEvent.mouseLocation
      let windowPoint = convertPoint(fromScreen: screenPoint)
      let location: SlideoutPlacement = windowPoint.x <= frame.width / 2 ? .left : .right
      if (location == preview.placement) && preview.state == .open {
        preview.startResize(mode: .slideout)
      } else {
        preview.startResize(mode: .content)
      }
    }

    var finalFrameSize = frameSize
    var minContent = preview.minimumContentWidth
    var minPreview = 0.0

    if inLiveResize && preview.resizingMode != .none {
      if preview.resizingMode == .content && preview.state == .open {
        minPreview = preview.slideoutWidth
      }
      if preview.resizingMode == .slideout {
        minPreview = preview.minimumSlideoutWidth
        minContent = preview.contentWidth
      }
    }
    finalFrameSize.width = max(finalFrameSize.width, minContent + minPreview)

    if !AppState.shared.preview.state.isAnimating {
      var size = frame.size
      // Only store the size of the window without the preview
      size.width = AppState.shared.preview.contentWidth
      saveWindowFrame(frame: NSRect(origin: frame.origin, size: size))
    }

    let minimumHeight = AppState.shared.popup.minimumHeight
    finalFrameSize.height = max(finalFrameSize.height, minimumHeight)

    return finalFrameSize
  }

  func windowWillMove(_ notification: Notification) {
    determinePreviewPlacement()
  }

  func windowDidMove(_ notification: Notification) {
    determinePreviewPlacement()
  }

  func windowWillStartLiveResize(_ notification: Notification) {
    AppState.shared.preview.cancelAutoOpen()
  }

  func windowDidEndLiveResize(_ notification: Notification) {
    AppState.shared.preview.startAutoOpen()
    if cards {
      Defaults[placement.sizePreference] = frame.size
      motion.offset = placement.hiddenOffset(for: frame.size)
    } else {
      AppState.shared.preview.endResize()
    }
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
    appState.preview.state = .closed
    appState.isEditingItem = false
    appState.searchExpanded = false
    appState.navigator.isDragAndDropInProgress = false
    appState.navigator.isManualMultiSelect = false
    if cards {
      appState.history.resetFilters()
      appState.navigator.select()
    }
  }

  /// Traditional wheels only report vertical ticks. Translate them over
  /// the horizontal history strip without intercepting trackpad gestures,
  /// modified scrolling or events in another window.
  override func sendEvent(_ event: NSEvent) {
    if event.type == .scrollWheel, cards,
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
  @State private var appState = AppState.shared

  let content: Content
  let motion: PanelMotion
  let onWindowDragEnded: () -> Void

  var body: some View {
    content
      // The safe area is ignored because the title bar still interferes with the geometry
      .ignoresSafeArea()
      .offset(motion.shown ? .zero : motion.offset)
      .opacity(motion.shown ? 1 : 0)
      .clipped()
      .gesture(
        DragGesture()
          .onEnded { _ in
            onWindowDragEnded()
          }
      )
  }
}
