import AppKit
import SecretScreenCore

@MainActor
protocol MainWindowControllerDelegate: AnyObject {
    func mainWindowDidSetOverlayEnabled(_ enabled: Bool)
    func mainWindowDidSelectStyle(_ style: MaskStyle)
    func mainWindowDidSetSpotlightEnabled(_ enabled: Bool)
    func mainWindowDidSelectSpotlightSize(_ size: SpotlightSize)
    func mainWindowDidChangeDimmedTransparency(_ transparency: Double)
    func mainWindowDidSetDisplayProtection(_ enabled: Bool, identifier: String) -> Bool
    func mainWindowDidChangeShortcut(_ shortcut: KeyboardShortcut, for action: ShortcutAction) -> ShortcutUpdateResult
    func mainWindowDidSetLaunchAtLoginEnabled(_ enabled: Bool) -> LaunchAtLoginUpdateResult
    func mainWindowDidSelectTheme(_ theme: AppTheme)
    func mainWindowDidSelectLanguage(_ language: AppLanguage)
    func mainWindowDidRequestCheckForUpdates()
    func mainWindowWillShow()
    func mainWindowWillClose()
}

enum MainInterfaceSection: Int, CaseIterable {
    case overview
    case shortcuts
    case settings
    case about

    func title(localizer: Localizer) -> String {
        switch self {
        case .overview: localizer.overview
        case .shortcuts: localizer.shortcuts
        case .settings: localizer.settings
        case .about: localizer.about
        }
    }

    var symbolName: String {
        switch self {
        case .overview:
            "house"
        case .shortcuts:
            "keyboard"
        case .settings:
            "gearshape"
        case .about:
            "info.circle"
        }
    }
}

@MainActor
final class MainWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private weak var delegate: MainWindowControllerDelegate?
    private var localizer: Localizer
    private let sidebarTable = NSTableView(frame: .zero)
    private let contentContainer = NSView(frame: .zero)
    private var overviewPage: OverviewPageView
    private var shortcutsPage: ShortcutsPageView
    private var settingsPage: AppSettingsPageView
    private var aboutPage: AboutPageView
    private var currentPage: NSView?
    private var softwareUpdateState: SoftwareUpdateViewState = .idle
    private(set) var currentSection: MainInterfaceSection = .overview

    var isWindowVisible: Bool { window?.isVisible ?? false }

    init(delegate: MainWindowControllerDelegate, language: AppLanguage) {
        self.delegate = delegate
        localizer = Localizer(language: language)
        overviewPage = OverviewPageView(localizer: localizer)
        shortcutsPage = ShortcutsPageView(localizer: localizer)
        settingsPage = AppSettingsPageView(localizer: localizer)
        aboutPage = AboutPageView(localizer: localizer)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1_080, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Secret Screen"
        window.titleVisibility = .visible
        window.minSize = NSSize(width: 900, height: 620)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.acceptsMouseMovedEvents = true
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.setFrameAutosaveName("SecretScreenMainWindow")
        if UserDefaults.standard.string(forKey: "NSWindow Frame SecretScreenMainWindow") == nil {
            window.center()
        }

        super.init(window: window)
        window.delegate = self
        configureContentView()
        configureActions()
        sidebarTable.selectRowIndexes(IndexSet(integer: MainInterfaceSection.overview.rawValue), byExtendingSelection: false)
        presentPage(for: .overview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func refresh(with state: AppPresentationState) {
        overviewPage.refresh(with: state)
        shortcutsPage.refresh(with: state)
        settingsPage.refresh(with: state)
    }

    func updateLanguage(_ language: AppLanguage) {
        guard localizer.language != language else { return }

        let section = currentSection
        let preservedFrame = window?.frame
        window?.disableScreenUpdatesUntilFlush()

        currentPage?.removeFromSuperview()
        currentPage = nil
        localizer = Localizer(language: language)
        overviewPage = OverviewPageView(localizer: localizer)
        shortcutsPage = ShortcutsPageView(localizer: localizer)
        settingsPage = AppSettingsPageView(localizer: localizer)
        aboutPage = AboutPageView(localizer: localizer)
        aboutPage.setUpdateState(softwareUpdateState)
        configureActions()

        sidebarTable.reloadData()
        sidebarTable.selectRowIndexes(IndexSet(integer: section.rawValue), byExtendingSelection: false)
        presentPage(for: section)
        window?.contentView?.layoutSubtreeIfNeeded()
        if let preservedFrame, window?.frame != preservedFrame {
            window?.setFrame(preservedFrame, display: false)
        }
    }

    func show(section: MainInterfaceSection = .overview, activate: Bool = true) {
        let row = section.rawValue
        if sidebarTable.selectedRow != row {
            sidebarTable.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        }
        presentPage(for: section)
        showCurrentPage(activate: activate)
    }

    func showCurrentPage(activate: Bool = true) {
        if currentPage == nil {
            show(section: .overview, activate: activate)
            return
        }
        delegate?.mainWindowWillShow()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        if activate {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func accessibilityDisplayOptionsDidChange() {
        overviewPage.preview.accessibilityDisplayOptionsDidChange()
    }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === window else { return }
        delegate?.mainWindowWillClose()
    }

    func updateSoftwareUpdateState(_ state: SoftwareUpdateViewState) {
        softwareUpdateState = state
        aboutPage.setUpdateState(state)
    }

    func tearDown() {
        window?.delegate = nil
        window?.orderOut(nil)
        window?.close()
        delegate = nil
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        MainInterfaceSection.allCases.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard MainInterfaceSection.allCases.indices.contains(row) else { return nil }
        let section = MainInterfaceSection.allCases[row]
        let identifier = NSUserInterfaceItemIdentifier("MainSidebarCell")

        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView(frame: .zero)
            cell.identifier = identifier

            let imageView = NSImageView(frame: .zero)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            cell.imageView = imageView
            cell.addSubview(imageView)
            imageView.translatesAutoresizingMaskIntoConstraints = false

            let textField = NSTextField(labelWithString: "")
            textField.font = .systemFont(ofSize: 14, weight: .medium)
            cell.textField = textField
            cell.addSubview(textField)
            textField.translatesAutoresizingMaskIntoConstraints = false

            NSLayoutConstraint.activate([
                imageView.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
                imageView.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                imageView.widthAnchor.constraint(equalToConstant: 20),
                imageView.heightAnchor.constraint(equalToConstant: 20),
                textField.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
                textField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
                textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }

        let title = section.title(localizer: localizer)
        cell.textField?.stringValue = title
        cell.imageView?.image = NSImage(
            systemSymbolName: section.symbolName,
            accessibilityDescription: title
        )
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let row = sidebarTable.selectedRow
        guard MainInterfaceSection.allCases.indices.contains(row) else { return }
        presentPage(for: MainInterfaceSection.allCases[row])
    }

    private func configureContentView() {
        guard let window else { return }

        let rootView = NSView(frame: window.contentLayoutRect)
        rootView.wantsLayer = true
        window.contentView = rootView

        let sidebar = NSVisualEffectView(frame: .zero)
        sidebar.material = .sidebar
        sidebar.blendingMode = .behindWindow
        sidebar.state = .active
        rootView.addSubview(sidebar)
        sidebar.translatesAutoresizingMaskIntoConstraints = false

        let appIcon = NSImageView(image: AppIconFactory.makeImage(size: 38))
        appIcon.imageScaling = .scaleProportionallyUpOrDown
        appIcon.setAccessibilityLabel("Secret Screen")
        let appTitle = makeLabel("Secret Screen", font: .systemFont(ofSize: 15, weight: .semibold))
        let appHeader = NSStackView(views: [appIcon, appTitle])
        appHeader.orientation = .horizontal
        appHeader.alignment = .centerY
        appHeader.spacing = 10
        sidebar.addSubview(appHeader)
        appHeader.translatesAutoresizingMaskIntoConstraints = false
        appIcon.translatesAutoresizingMaskIntoConstraints = false

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("MainSidebarColumn"))
        sidebarTable.addTableColumn(column)
        sidebarTable.headerView = nil
        sidebarTable.rowHeight = 42
        sidebarTable.intercellSpacing = NSSize(width: 0, height: 4)
        sidebarTable.backgroundColor = .clear
        sidebarTable.selectionHighlightStyle = .regular
        sidebarTable.style = .sourceList
        sidebarTable.dataSource = self
        sidebarTable.delegate = self
        sidebarTable.allowsEmptySelection = false
        sidebarTable.focusRingType = .default
        sidebarTable.reloadData()

        let sidebarScrollView = NSScrollView(frame: .zero)
        sidebarScrollView.drawsBackground = false
        sidebarScrollView.hasVerticalScroller = false
        sidebarScrollView.documentView = sidebarTable
        sidebar.addSubview(sidebarScrollView)
        sidebarScrollView.translatesAutoresizingMaskIntoConstraints = false

        let divider = NSBox(frame: .zero)
        divider.boxType = .separator
        rootView.addSubview(divider)
        divider.translatesAutoresizingMaskIntoConstraints = false

        rootView.addSubview(contentContainer)
        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            sidebar.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            sidebar.topAnchor.constraint(equalTo: rootView.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 200),
            appHeader.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 18),
            appHeader.trailingAnchor.constraint(lessThanOrEqualTo: sidebar.trailingAnchor, constant: -12),
            appHeader.topAnchor.constraint(equalTo: sidebar.topAnchor, constant: 18),
            appIcon.widthAnchor.constraint(equalToConstant: 38),
            appIcon.heightAnchor.constraint(equalToConstant: 38),
            sidebarScrollView.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 8),
            sidebarScrollView.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -8),
            sidebarScrollView.topAnchor.constraint(equalTo: appHeader.bottomAnchor, constant: 18),
            sidebarScrollView.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor, constant: -12),
            divider.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            divider.topAnchor.constraint(equalTo: rootView.topAnchor),
            divider.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
            divider.widthAnchor.constraint(equalToConstant: 1),
            contentContainer.leadingAnchor.constraint(equalTo: divider.trailingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            contentContainer.topAnchor.constraint(equalTo: rootView.topAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
        ])
    }

    private func configureActions() {
        overviewPage.statusCard.onOverlayChanged = { [weak self] enabled in
            self?.delegate?.mainWindowDidSetOverlayEnabled(enabled)
        }

        for settings in [overviewPage.settings] {
            settings.onStyleChanged = { [weak self] style in
                self?.delegate?.mainWindowDidSelectStyle(style)
            }
            settings.onSpotlightChanged = { [weak self] enabled in
                self?.delegate?.mainWindowDidSetSpotlightEnabled(enabled)
            }
            settings.onSizeChanged = { [weak self] size in
                self?.delegate?.mainWindowDidSelectSpotlightSize(size)
            }
            settings.onTransparencyChanged = { [weak self] transparency in
                self?.delegate?.mainWindowDidChangeDimmedTransparency(transparency)
            }
        }
        overviewPage.protectedDisplays.onSelectionChanged = { [weak self] identifier, enabled in
            self?.delegate?.mainWindowDidSetDisplayProtection(enabled, identifier: identifier) ?? false
        }
        shortcutsPage.onShortcutChanged = { [weak self] action, shortcut in
            self?.delegate?.mainWindowDidChangeShortcut(shortcut, for: action) ?? .unavailable
        }
        settingsPage.onLaunchAtLoginChanged = { [weak self] enabled in
            self?.delegate?.mainWindowDidSetLaunchAtLoginEnabled(enabled) ?? .unavailable
        }
        settingsPage.onThemeChanged = { [weak self] theme in
            self?.delegate?.mainWindowDidSelectTheme(theme)
        }
        settingsPage.onLanguageChanged = { [weak self] language in
            self?.delegate?.mainWindowDidSelectLanguage(language)
        }
        aboutPage.onCheckForUpdates = { [weak self] in
            self?.delegate?.mainWindowDidRequestCheckForUpdates()
        }
    }

    private func presentPage(for section: MainInterfaceSection) {
        let preservedFrame = window?.frame
        let page: NSView
        switch section {
        case .overview:
            page = overviewPage
        case .shortcuts:
            page = shortcutsPage
        case .settings:
            page = settingsPage
        case .about:
            page = aboutPage
        }

        currentSection = section
        guard currentPage !== page else { return }
        currentPage?.removeFromSuperview()
        currentPage = page
        contentContainer.addSubview(page)
        page.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            page.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            page.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            page.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
        ])
        window?.contentView?.layoutSubtreeIfNeeded()
        if let preservedFrame, window?.frame != preservedFrame {
            window?.setFrame(preservedFrame, display: false)
        }
    }
}
