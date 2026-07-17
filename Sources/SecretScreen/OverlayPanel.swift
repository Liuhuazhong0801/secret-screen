import AppKit
import SecretScreenCore

@MainActor
final class OverlayPanel: NSPanel {
    let overlayView: OverlayContentView
    private(set) var coveredScreenFrame: CGRect

    init(screen: NSScreen, style: MaskStyle, dimmedTransparency: Double) {
        coveredScreenFrame = screen.frame
        overlayView = OverlayContentView(
            frame: NSRect(origin: .zero, size: screen.frame.size),
            style: style,
            dimmedTransparency: dimmedTransparency
        )

        // The `screen:` convenience initializer redispatches to this subclass's
        // unavailable four-argument initializer. Initialize directly, then place
        // the panel on the target screen with `setFrame` below.
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .screenSaver
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        canHide = false
        ignoresMouseEvents = true
        isMovable = false
        isMovableByWindowBackground = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        isRestorable = false
        tabbingMode = .disallowed
        collectionBehavior = [
            .canJoinAllSpaces,
            .canJoinAllApplications,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle,
        ]
        contentView = overlayView
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func updateScreen(_ screen: NSScreen) {
        coveredScreenFrame = screen.frame
        setFrame(screen.frame, display: false)
        overlayView.frame = NSRect(origin: .zero, size: screen.frame.size)
        overlayView.needsLayout = true
    }
}
