import AppKit
import SecretScreenCore

@MainActor
final class OverlayController: NSObject {
    private static let menuCompatibleLevel = NSWindow.Level(
        rawValue: NSWindow.Level.popUpMenu.rawValue - 1
    )

    private var panels: [OverlayPanel] = []
    private var mouseTimer: Timer?
    private var lastMouseLocation: CGPoint?
    private weak var activePanel: OverlayPanel?
    private weak var menuPanel: OverlayPanel?

    private(set) var isEnabled = false
    private(set) var isSpotlightEnabled: Bool
    private var style: MaskStyle
    private var spotlightSize: SpotlightSize
    private var dimmedTransparency: Double
    private var protectedDisplayIdentifiers: Set<String>?
    private var isMenuPresented = false
    private var isTornDown = false

    init(
        style: MaskStyle,
        spotlightSize: SpotlightSize,
        spotlightEnabled: Bool,
        dimmedTransparency: Double,
        protectedDisplayIdentifiers: Set<String>?
    ) {
        self.style = style
        self.spotlightSize = spotlightSize
        self.dimmedTransparency = DimmedTransparency.clamped(dimmedTransparency)
        self.protectedDisplayIdentifiers = protectedDisplayIdentifiers
        isSpotlightEnabled = style.allowsSpotlightDisabled ? spotlightEnabled : true
        super.init()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidBecomeActive(_:)),
            name: NSApplication.didBecomeActiveNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(workspaceDidWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(workspaceSessionDidBecomeActive(_:)),
            name: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(accessibilityDisplayOptionsDidChange(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled, !isTornDown else { return }
        isEnabled = enabled

        if enabled {
            rebuildPanels()
            if isSpotlightEnabled {
                startMouseTracking()
            }
        } else {
            stopMouseTracking()
            isMenuPresented = false
            menuPanel = nil
            hidePanels()
            lastMouseLocation = nil
        }
    }

    func setStyle(_ style: MaskStyle) {
        guard self.style != style else { return }
        let shouldForceSpotlight = !style.allowsSpotlightDisabled && !isSpotlightEnabled
        if shouldForceSpotlight {
            isSpotlightEnabled = true
            lastMouseLocation = nil
            activePanel = nil
        }
        self.style = style
        updateSpotlight(force: true)
        if shouldForceSpotlight, isEnabled {
            startMouseTracking()
        }
    }

    func setSpotlightSize(_ size: SpotlightSize) {
        guard spotlightSize != size else { return }
        spotlightSize = size
        updateSpotlight(force: true)
    }

    func setDimmedTransparency(_ transparency: Double) {
        let resolvedTransparency = DimmedTransparency.clamped(transparency)
        guard dimmedTransparency != resolvedTransparency else { return }
        dimmedTransparency = resolvedTransparency
        for panel in panels {
            panel.overlayView.update(
                style: style,
                dimmedTransparency: dimmedTransparency,
                spotlightRect: panel.overlayView.spotlightRect
            )
        }
    }

    func setProtectedDisplayIdentifiers(_ identifiers: Set<String>) {
        guard !identifiers.isEmpty, protectedDisplayIdentifiers != identifiers else { return }
        protectedDisplayIdentifiers = identifiers
        if isEnabled {
            rebuildPanels()
        }
    }

    func setSpotlightEnabled(_ enabled: Bool) {
        let resolvedEnabled = style.allowsSpotlightDisabled ? enabled : true
        guard isSpotlightEnabled != resolvedEnabled else { return }
        isSpotlightEnabled = resolvedEnabled
        lastMouseLocation = nil
        activePanel = nil

        if resolvedEnabled {
            updateSpotlight(force: true)
            if isEnabled {
                startMouseTracking()
            }
        } else {
            stopMouseTracking()
            updateSpotlight(force: true)
        }
    }

    func setMenuPresented(_ presented: Bool, on screen: NSScreen? = nil) {
        guard isMenuPresented != presented else { return }
        isMenuPresented = presented
        if presented {
            if let screen {
                menuPanel = panels.first { panel in
                    panel.coveredScreenFrame == screen.frame
                }
            } else {
                menuPanel = panels.first { panel in
                    ScreenCoordinateMapper.contains(NSEvent.mouseLocation, in: panel.coveredScreenFrame)
                } ?? activePanel
            }
        } else {
            menuPanel = nil
        }
        guard isEnabled else { return }

        for panel in panels {
            panel.level = presented && panel === menuPanel
                ? Self.menuCompatibleLevel
                : .screenSaver
            panel.orderFrontRegardless()
        }
    }

    func tearDown() {
        guard !isTornDown else { return }
        isTornDown = true
        stopMouseTracking()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        closePanels()
        isEnabled = false
    }

    @objc
    private func screenParametersDidChange(_ notification: Notification) {
        guard isEnabled else { return }
        rebuildPanels()
    }

    @objc
    private func applicationDidBecomeActive(_ notification: Notification) {
        restorePanelsIfNeeded(resetMenuState: false)
    }

    @objc
    private func workspaceDidWake(_ notification: Notification) {
        restorePanelsIfNeeded(resetMenuState: true)
    }

    @objc
    private func workspaceSessionDidBecomeActive(_ notification: Notification) {
        restorePanelsIfNeeded(resetMenuState: true)
    }

    @objc
    private func accessibilityDisplayOptionsDidChange(_ notification: Notification) {
        for panel in panels {
            panel.overlayView.accessibilityDisplayOptionsDidChange()
        }
    }

    @objc
    private func pollMouseLocation(_ timer: Timer) {
        updateSpotlight(force: false)
    }

    private func rebuildPanels() {
        let oldPanels = panels
        isMenuPresented = false
        menuPanel = nil
        let newPanels = protectedScreens().map { screen in
            OverlayPanel(
                screen: screen,
                style: style,
                dimmedTransparency: dimmedTransparency
            )
        }
        panels = newPanels
        activePanel = nil
        lastMouseLocation = nil
        updateSpotlight(force: true)
        showPanels()

        for panel in oldPanels {
            panel.orderOut(nil)
            panel.close()
        }
    }

    private func closePanels() {
        for panel in panels {
            panel.orderOut(nil)
            panel.close()
        }
        panels.removeAll()
        activePanel = nil
        menuPanel = nil
    }

    private func showPanels() {
        for panel in panels {
            panel.level = isMenuPresented && panel === menuPanel
                ? Self.menuCompatibleLevel
                : .screenSaver
            panel.orderFrontRegardless()
        }
    }

    private func hidePanels() {
        for panel in panels {
            panel.orderOut(nil)
        }
    }

    private func restorePanelsIfNeeded(resetMenuState: Bool) {
        guard isEnabled else { return }
        if resetMenuState {
            isMenuPresented = false
            menuPanel = nil
        }

        let currentFrames = protectedScreens().map(\.frame)
        let panelFrames = panels.map(\.coveredScreenFrame)
        if currentFrames != panelFrames {
            rebuildPanels()
        } else {
            lastMouseLocation = nil
            updateSpotlight(force: true)
            showPanels()
        }
    }

    private func startMouseTracking() {
        guard mouseTimer == nil else { return }
        let timer = Timer(
            timeInterval: 1.0 / 60.0,
            target: self,
            selector: #selector(pollMouseLocation(_:)),
            userInfo: nil,
            repeats: true
        )
        RunLoop.main.add(timer, forMode: .common)
        mouseTimer = timer
    }

    private func stopMouseTracking() {
        mouseTimer?.invalidate()
        mouseTimer = nil
    }

    private func protectedScreens() -> [NSScreen] {
        guard let protectedDisplayIdentifiers else { return NSScreen.screens }
        return NSScreen.screens.filter { screen in
            protectedDisplayIdentifiers.contains(DisplayIdentity.identifier(for: screen))
        }
    }

    private func updateSpotlight(force: Bool) {
        guard isEnabled, !panels.isEmpty else { return }

        guard isSpotlightEnabled else {
            lastMouseLocation = nil
            activePanel = nil
            for panel in panels {
                panel.overlayView.update(
                    style: style,
                    dimmedTransparency: dimmedTransparency,
                    spotlightRect: nil
                )
            }
            return
        }

        let mouseLocation = NSEvent.mouseLocation
        if !force, mouseLocation == lastMouseLocation {
            return
        }
        lastMouseLocation = mouseLocation

        let previousActivePanel = activePanel
        let currentActivePanel = panels.first { panel in
            ScreenCoordinateMapper.contains(mouseLocation, in: panel.coveredScreenFrame)
        }
        activePanel = currentActivePanel

        if let previousActivePanel, previousActivePanel !== currentActivePanel {
            previousActivePanel.overlayView.update(
                style: style,
                dimmedTransparency: dimmedTransparency,
                spotlightRect: nil
            )
            if previousActivePanel !== menuPanel {
                previousActivePanel.level = .screenSaver
            }
        }

        if force {
            for panel in panels where panel !== currentActivePanel {
                panel.overlayView.update(
                    style: style,
                    dimmedTransparency: dimmedTransparency,
                    spotlightRect: nil
                )
            }
        }

        guard let currentActivePanel else { return }
        let pointInView = ScreenCoordinateMapper.localPoint(
            for: mouseLocation,
            in: currentActivePanel.coveredScreenFrame
        )
        let spotlightRect = SpotlightGeometry.clampedRect(
            centeredAt: pointInView,
            inside: currentActivePanel.overlayView.bounds,
            preferredSize: spotlightSize.dimensions
        )
        currentActivePanel.overlayView.update(
            style: style,
            dimmedTransparency: dimmedTransparency,
            spotlightRect: spotlightRect
        )
    }
}
