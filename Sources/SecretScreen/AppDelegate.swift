import AppKit
import SecretScreenCore
import ServiceManagement
import Sparkle

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, StatusMenuControllerDelegate,
    MainWindowControllerDelegate, SPUUpdaterDelegate
{
    private var preferences: PreferencesStore?
    private var overlayController: OverlayController?
    private var statusMenuController: StatusMenuController?
    private var mainWindowController: MainWindowController?
    private var overlayHotKey: GlobalHotKey?
    private var spotlightHotKey: GlobalHotKey?
    private lazy var updaterController = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: self,
        userDriverDelegate: nil
    )
    private(set) var isOverlayHotKeyAvailable = false
    private(set) var isSpotlightHotKeyAvailable = false

    var isOverlayEnabled: Bool { overlayController?.isEnabled ?? false }
    var selectedMaskStyle: MaskStyle { preferences?.maskStyle ?? .dimmed }
    var selectedSpotlightSize: SpotlightSize { preferences?.spotlightSize ?? .medium }
    var isSpotlightEnabled: Bool { preferences?.spotlightEnabled ?? true }
    var selectedDimmedTransparency: Double { preferences?.dimmedTransparency ?? DimmedTransparency.defaultValue }
    var overlayShortcut: KeyboardShortcut { preferences?.overlayShortcut ?? .defaultOverlayToggle }
    var spotlightShortcut: KeyboardShortcut { preferences?.spotlightShortcut ?? .defaultSpotlightToggle }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = NSApp.setActivationPolicy(.accessory)
        NSApp.applicationIconImage = AppIconFactory.makeImage(size: 512)

        let preferences = PreferencesStore()
        self.preferences = preferences
        applyTheme(preferences.appTheme)
        configureApplicationMenu(language: preferences.appLanguage)

        let overlayController = OverlayController(
            style: preferences.maskStyle,
            spotlightSize: preferences.spotlightSize,
            spotlightEnabled: preferences.spotlightEnabled,
            dimmedTransparency: preferences.dimmedTransparency,
            protectedDisplayIdentifiers: preferences.protectedDisplayIdentifiers
        )
        self.overlayController = overlayController
        createPresentationControllers(language: preferences.appLanguage)
        updaterController.startUpdater()
        registerInitialHotKeys()

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(accessibilityDisplayOptionsDidChange(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        refreshPresentation()
        if !preferences.hasCompletedFirstLaunch {
            mainWindowController?.show(section: .overview)
            preferences.markFirstLaunchCompleted()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        overlayHotKey?.unregister()
        spotlightHotKey?.unregister()
        overlayHotKey = nil
        spotlightHotKey = nil
        overlayController?.tearDown()
        overlayController = nil
        statusMenuController?.tearDown()
        statusMenuController = nil
        mainWindowController?.tearDown()
        mainWindowController = nil
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationDidBecomeActive(_ notification: Notification) { refreshPresentation() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        refreshPresentation()
        return false
    }

    func statusMenuDidRequestShowMainWindow() { mainWindowController?.showCurrentPage() }
    func statusMenuDidRequestToggle() { toggleOverlay() }
    func statusMenuDidRequestToggleSpotlight() { toggleSpotlight() }
    func statusMenuDidSelectStyle(_ style: MaskStyle) { setMaskStyle(style) }
    func statusMenuDidSelectSize(_ size: SpotlightSize) { setSpotlightSize(size) }
    func statusMenuDidChangeDimmedTransparency(_ transparency: Double) { setDimmedTransparency(transparency) }
    func statusMenuWillOpen(on screen: NSScreen?) { overlayController?.setMenuPresented(true, on: screen) }
    func statusMenuDidClose() { overlayController?.setMenuPresented(false) }

    func mainWindowDidSetOverlayEnabled(_ enabled: Bool) { setOverlayEnabled(enabled) }
    func mainWindowDidSelectStyle(_ style: MaskStyle) { setMaskStyle(style) }
    func mainWindowDidSetSpotlightEnabled(_ enabled: Bool) { setSpotlightEnabled(enabled) }
    func mainWindowDidSelectSpotlightSize(_ size: SpotlightSize) { setSpotlightSize(size) }
    func mainWindowDidChangeDimmedTransparency(_ transparency: Double) { setDimmedTransparency(transparency) }
    func mainWindowDidSetDisplayProtection(_ enabled: Bool, identifier: String) -> Bool {
        setDisplayProtection(enabled, identifier: identifier)
    }
    func mainWindowDidChangeShortcut(
        _ shortcut: KeyboardShortcut,
        for action: ShortcutAction
    ) -> ShortcutUpdateResult {
        updateShortcut(shortcut, for: action)
    }
    func mainWindowDidSetLaunchAtLoginEnabled(_ enabled: Bool) -> LaunchAtLoginUpdateResult {
        updateLaunchAtLogin(enabled)
    }
    func mainWindowDidSelectTheme(_ theme: AppTheme) {
        preferences?.setAppTheme(theme)
        applyTheme(theme)
        refreshPresentation()
    }
    func mainWindowDidSelectLanguage(_ language: AppLanguage) {
        guard let preferences, preferences.appLanguage != language else { return }
        preferences.setAppLanguage(language)
        Task { @MainActor [weak self] in
            guard self?.preferences?.appLanguage == language else { return }
            self?.updatePresentationLanguage(language)
        }
    }
    func mainWindowDidRequestCheckForUpdates() {
        guard updaterController.updater.canCheckForUpdates else { return }
        mainWindowController?.updateSoftwareUpdateState(.checking)
        updaterController.checkForUpdates(nil)
    }
    func mainWindowWillShow() {
        _ = NSApp.setActivationPolicy(.regular)
    }
    func mainWindowWillClose() {
        _ = NSApp.setActivationPolicy(.accessory)
    }

    @objc private func showAbout(_ sender: Any?) { mainWindowController?.show(section: .about) }
    @objc private func accessibilityDisplayOptionsDidChange(_ notification: Notification) {
        mainWindowController?.accessibilityDisplayOptionsDidChange()
    }
    @objc private func screenParametersDidChange(_ notification: Notification) {
        refreshPresentation()
    }

    private func createPresentationControllers(language: AppLanguage) {
        mainWindowController = MainWindowController(delegate: self, language: language)
        statusMenuController = StatusMenuController(delegate: self, language: language)
    }

    private func updatePresentationLanguage(_ language: AppLanguage) {
        mainWindowController?.updateLanguage(language)
        statusMenuController?.updateLanguage(language)
        configureApplicationMenu(language: language)
        refreshPresentation()
    }

    private func registerInitialHotKeys() {
        overlayHotKey = makeHotKey(action: .overlayToggle, shortcut: overlayShortcut)
        spotlightHotKey = makeHotKey(action: .spotlightToggle, shortcut: spotlightShortcut)
        isOverlayHotKeyAvailable = register(overlayHotKey, action: .overlayToggle)
        isSpotlightHotKeyAvailable = register(spotlightHotKey, action: .spotlightToggle)
    }

    private func makeHotKey(action: ShortcutAction, shortcut: KeyboardShortcut) -> GlobalHotKey {
        switch action {
        case .overlayToggle:
            GlobalHotKey(actionKind: action, shortcut: shortcut) { [weak self] in self?.toggleOverlay() }
        case .spotlightToggle:
            GlobalHotKey(actionKind: action, shortcut: shortcut) { [weak self] in self?.toggleSpotlight() }
        }
    }

    private func register(_ hotKey: GlobalHotKey?, action: ShortcutAction) -> Bool {
        guard let hotKey else { return false }
        do {
            try hotKey.register()
            return true
        } catch {
            NSLog("Secret Screen \(action) shortcut unavailable: \(error)")
            return false
        }
    }

    private func updateShortcut(_ shortcut: KeyboardShortcut, for action: ShortcutAction) -> ShortcutUpdateResult {
        guard shortcut.isValid, let preferences else { return .invalid }
        let other = action == .overlayToggle ? preferences.spotlightShortcut : preferences.overlayShortcut
        guard !shortcut.conflicts(with: other) else { return .conflictsWithOtherAction }
        let previous = action == .overlayToggle ? preferences.overlayShortcut : preferences.spotlightShortcut
        if shortcut.conflicts(with: previous) { return .success }

        let oldHotKey = action == .overlayToggle ? overlayHotKey : spotlightHotKey
        oldHotKey?.unregister()
        let candidate = makeHotKey(action: action, shortcut: shortcut)
        guard register(candidate, action: action) else {
            let restored = makeHotKey(action: action, shortcut: previous)
            let restoredAvailable = register(restored, action: action)
            setHotKey(restored, available: restoredAvailable, for: action)
            refreshPresentation()
            return .unavailable
        }

        preferences.setShortcut(shortcut, for: action)
        setHotKey(candidate, available: true, for: action)
        refreshPresentation()
        return .success
    }

    private func updateLaunchAtLogin(_ enabled: Bool) -> LaunchAtLoginUpdateResult {
        let service = SMAppService.mainApp
        do {
            if enabled {
                switch service.status {
                case .enabled:
                    break
                case .requiresApproval:
                    refreshPresentation()
                    return .requiresApproval
                case .notRegistered, .notFound:
                    try service.register()
                @unknown default:
                    try service.register()
                }
            } else {
                switch service.status {
                case .enabled, .requiresApproval:
                    try service.unregister()
                case .notRegistered, .notFound:
                    break
                @unknown default:
                    try service.unregister()
                }
            }
        } catch {
            NSLog("Secret Screen launch-at-login update failed: \(error)")
            refreshPresentation()
            return service.status == .requiresApproval ? .requiresApproval : .unavailable
        }

        refreshPresentation()
        if enabled, service.status == .requiresApproval { return .requiresApproval }
        let matchesRequestedState = (service.status == .enabled) == enabled
        return matchesRequestedState ? .success : .unavailable
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        mainWindowController?.updateSoftwareUpdateState(
            .available(version: item.displayVersionString)
        )
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        mainWindowController?.updateSoftwareUpdateState(.upToDate(version: currentAppVersion))
    }

    func updater(
        _ updater: SPUUpdater,
        willDownloadUpdate item: SUAppcastItem,
        with request: NSMutableURLRequest
    ) {
        mainWindowController?.updateSoftwareUpdateState(
            .downloading(version: item.displayVersionString)
        )
    }

    func updater(_ updater: SPUUpdater, didDownloadUpdate item: SUAppcastItem) {
        mainWindowController?.updateSoftwareUpdateState(
            .downloaded(version: item.displayVersionString)
        )
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        let updateError = error as NSError
        if updateError.domain == SUSparkleErrorDomain {
            switch updateError.code {
            case Int(SUError.noUpdateError.rawValue):
                mainWindowController?.updateSoftwareUpdateState(
                    .upToDate(version: currentAppVersion)
                )
                return
            case Int(SUError.installationCanceledError.rawValue):
                mainWindowController?.updateSoftwareUpdateState(.idle)
                return
            default:
                break
            }
        }

        let localizer = Localizer(language: preferences?.appLanguage ?? .english)
        mainWindowController?.updateSoftwareUpdateState(
            .failed(message: localizer.updateErrorUnknown)
        )
        NSLog("Secret Screen Sparkle update failed: \(error)")
    }

    private var currentAppVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.0.0"
    }

    private func setHotKey(_ hotKey: GlobalHotKey, available: Bool, for action: ShortcutAction) {
        switch action {
        case .overlayToggle:
            overlayHotKey = hotKey
            isOverlayHotKeyAvailable = available
        case .spotlightToggle:
            spotlightHotKey = hotKey
            isSpotlightHotKeyAvailable = available
        }
    }

    private func toggleOverlay() { setOverlayEnabled(!(overlayController?.isEnabled ?? false)) }
    private func setOverlayEnabled(_ enabled: Bool) {
        overlayController?.setEnabled(enabled)
        refreshPresentation()
    }
    private func toggleSpotlight() {
        guard let preferences else { return }
        setSpotlightEnabled(!preferences.spotlightEnabled)
    }
    private func setSpotlightEnabled(_ enabled: Bool) {
        guard let preferences, let overlayController else { return }
        preferences.setSpotlightEnabled(enabled)
        overlayController.setSpotlightEnabled(enabled)
        refreshPresentation()
    }
    private func setMaskStyle(_ style: MaskStyle) {
        guard let preferences, let overlayController else { return }
        preferences.setMaskStyle(style)
        overlayController.setStyle(style)
        overlayController.setSpotlightEnabled(preferences.spotlightEnabled)
        refreshPresentation()
    }
    private func setSpotlightSize(_ size: SpotlightSize) {
        preferences?.setSpotlightSize(size)
        overlayController?.setSpotlightSize(size)
        refreshPresentation()
    }
    private func setDimmedTransparency(_ transparency: Double) {
        guard let preferences, let overlayController else { return }
        preferences.setDimmedTransparency(transparency)
        overlayController.setDimmedTransparency(preferences.dimmedTransparency)
        refreshPresentation()
    }

    private func setDisplayProtection(_ enabled: Bool, identifier: String) -> Bool {
        guard let preferences, let overlayController else { return false }
        let connectedIdentifiers = Set(NSScreen.screens.map(DisplayIdentity.identifier(for:)))
        guard connectedIdentifiers.contains(identifier) else {
            refreshPresentation()
            return false
        }

        var selectedIdentifiers = preferences.protectedDisplayIdentifiers ?? connectedIdentifiers
        if enabled {
            selectedIdentifiers.insert(identifier)
        } else {
            let selectedConnectedIdentifiers = selectedIdentifiers.intersection(connectedIdentifiers)
            guard selectedConnectedIdentifiers.contains(identifier), selectedConnectedIdentifiers.count > 1 else {
                refreshPresentation()
                return false
            }
            selectedIdentifiers.remove(identifier)
        }

        preferences.setProtectedDisplayIdentifiers(selectedIdentifiers)
        overlayController.setProtectedDisplayIdentifiers(selectedIdentifiers)
        refreshPresentation()
        return true
    }

    private func refreshPresentation() {
        guard let preferences, let overlayController else { return }
        let state = AppPresentationState(
            isOverlayEnabled: overlayController.isEnabled,
            maskStyle: preferences.maskStyle,
            spotlightSize: preferences.spotlightSize,
            isSpotlightEnabled: preferences.spotlightEnabled,
            dimmedTransparency: preferences.dimmedTransparency,
            appTheme: preferences.appTheme,
            appLanguage: preferences.appLanguage,
            overlayShortcut: preferences.overlayShortcut,
            spotlightShortcut: preferences.spotlightShortcut,
            isLaunchAtLoginEnabled: SMAppService.mainApp.status == .enabled,
            launchAtLoginRequiresApproval: SMAppService.mainApp.status == .requiresApproval,
            isOverlayShortcutAvailable: isOverlayHotKeyAvailable,
            isSpotlightShortcutAvailable: isSpotlightHotKeyAvailable,
            protectedDisplays: protectedDisplayOptions(preferences: preferences)
        )
        mainWindowController?.refresh(with: state)
        statusMenuController?.refresh()
    }

    private func protectedDisplayOptions(preferences: PreferencesStore) -> [ProtectedDisplayOption] {
        let screens = NSScreen.screens
        let selectedIdentifiers = preferences.protectedDisplayIdentifiers
        return screens.enumerated().map { index, screen in
            let identifier = DisplayIdentity.identifier(for: screen)
            let dimensions = DisplayIdentity.pixelDimensions(for: screen)
            return ProtectedDisplayOption(
                identifier: identifier,
                name: screen.localizedName,
                pixelWidth: dimensions.width,
                pixelHeight: dimensions.height,
                isMain: index == 0,
                isSelected: selectedIdentifiers?.contains(identifier) ?? true
            )
        }
    }

    private func applyTheme(_ theme: AppTheme) {
        switch theme {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func configureApplicationMenu(language: AppLanguage) {
        let localizer = Localizer(language: language)
        let mainMenu = NSMenu(title: "Main Menu")
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Secret Screen")
        let aboutItem = NSMenuItem(title: localizer.appAbout, action: #selector(showAbout(_:)), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        appMenu.addItem(.separator())
        let hideItem = NSMenuItem(title: localizer.hideApp, action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hideItem.target = NSApp
        appMenu.addItem(hideItem)
        appMenu.addItem(.separator())
        let quitItem = NSMenuItem(title: localizer.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: localizer.fileMenu)
        let closeItem = NSMenuItem(title: localizer.closeWindow, action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        closeItem.target = nil
        fileMenu.addItem(closeItem)
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: localizer.windowMenu)
        let minimizeItem = NSMenuItem(title: localizer.minimize, action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        minimizeItem.target = nil
        windowMenu.addItem(minimizeItem)
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)
        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }
}
