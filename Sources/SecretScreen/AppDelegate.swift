import AppKit
import SecretScreenCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, StatusMenuControllerDelegate, MainWindowControllerDelegate {
    private var preferences: PreferencesStore?
    private var overlayController: OverlayController?
    private var statusMenuController: StatusMenuController?
    private var mainWindowController: MainWindowController?
    private var overlayHotKey: GlobalHotKey?
    private var spotlightHotKey: GlobalHotKey?
    private let softwareUpdateService = SoftwareUpdateService()
    private var softwareUpdateTask: Task<Void, Never>?
    private var downloadedInstallerURL: URL?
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
            dimmedTransparency: preferences.dimmedTransparency
        )
        self.overlayController = overlayController
        createPresentationControllers(language: preferences.appLanguage)
        registerInitialHotKeys()

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(accessibilityDisplayOptionsDidChange(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
        refreshPresentation()
        if !preferences.hasCompletedFirstLaunch {
            mainWindowController?.show(section: .overview)
            preferences.markFirstLaunchCompleted()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        softwareUpdateTask?.cancel()
        softwareUpdateTask = nil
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
        if
            let installerURL = downloadedInstallerURL,
            FileManager.default.fileExists(atPath: installerURL.path)
        {
            presentInstallerReadyAlert(installerURL: installerURL)
        } else {
            downloadedInstallerURL = nil
            checkForSoftwareUpdate()
        }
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

    private func checkForSoftwareUpdate() {
        guard softwareUpdateTask == nil else { return }
        let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        mainWindowController?.updateSoftwareUpdateState(.checking)

        softwareUpdateTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { softwareUpdateTask = nil }
            do {
                guard let update = try await softwareUpdateService.latestUpdate(currentVersion: currentVersion) else {
                    mainWindowController?.updateSoftwareUpdateState(.upToDate(version: currentVersion))
                    return
                }

                mainWindowController?.updateSoftwareUpdateState(.available(version: update.displayVersion))
                switch presentUpdateAvailableAlert(currentVersion: currentVersion, update: update) {
                case .alertFirstButtonReturn:
                    mainWindowController?.updateSoftwareUpdateState(.downloading(version: update.displayVersion))
                    let installerURL = try await softwareUpdateService.downloadAndVerify(update)
                    downloadedInstallerURL = installerURL
                    mainWindowController?.updateSoftwareUpdateState(.downloaded(version: update.displayVersion))
                    presentInstallerReadyAlert(installerURL: installerURL)
                case .alertSecondButtonReturn:
                    NSWorkspace.shared.open(update.releasePageURL)
                default:
                    break
                }
            } catch is CancellationError {
                mainWindowController?.updateSoftwareUpdateState(.idle)
            } catch {
                mainWindowController?.updateSoftwareUpdateState(.failed(message: softwareUpdateErrorMessage(error)))
            }
        }
    }

    private func presentUpdateAvailableAlert(
        currentVersion: String,
        update: SoftwareUpdate
    ) -> NSApplication.ModalResponse {
        let localizer = Localizer(language: preferences?.appLanguage ?? .english)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = localizer.updateFoundTitle
        alert.informativeText = localizer.updateFoundMessage(
            current: currentVersion,
            latest: update.displayVersion
        )
        alert.addButton(withTitle: localizer.downloadUpdate)
        alert.addButton(withTitle: localizer.viewReleaseNotes)
        alert.addButton(withTitle: localizer.cancel)
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }

    private func presentInstallerReadyAlert(installerURL: URL) {
        let localizer = Localizer(language: preferences?.appLanguage ?? .english)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = localizer.updateReadyTitle
        alert.informativeText = localizer.updateReadyMessage(fileName: installerURL.lastPathComponent)
        alert.addButton(withTitle: localizer.openInstallerAndQuit)
        alert.addButton(withTitle: localizer.later)
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        if NSWorkspace.shared.open(installerURL) {
            NSApp.terminate(nil)
        } else {
            mainWindowController?.updateSoftwareUpdateState(
                .failed(message: localizer.updateErrorOpenInstaller)
            )
        }
    }

    private func softwareUpdateErrorMessage(_ error: Error) -> String {
        let localizer = Localizer(language: preferences?.appLanguage ?? .english)
        if error is URLError { return localizer.updateErrorNetwork }
        guard let updateError = error as? SoftwareUpdateError else {
            return localizer.updateErrorUnknown
        }
        switch updateError {
        case .invalidResponse:
            return localizer.updateErrorNetwork
        case .invalidCurrentVersion, .invalidRelease:
            return localizer.updateErrorInvalidRelease
        case .noCompatibleAsset:
            return localizer.updateErrorNoCompatibleAsset
        case .missingDigest:
            return localizer.updateErrorMissingDigest
        case .checksumMismatch:
            return localizer.updateErrorChecksumMismatch
        case .downloadsDirectoryUnavailable:
            return localizer.updateErrorDownloadsDirectory
        }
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
            isSpotlightShortcutAvailable: isSpotlightHotKeyAvailable
        )
        mainWindowController?.refresh(with: state)
        statusMenuController?.refresh()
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
