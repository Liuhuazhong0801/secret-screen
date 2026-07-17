import AppKit
import SecretScreenCore

@MainActor
protocol StatusMenuControllerDelegate: AnyObject {
    var isOverlayEnabled: Bool { get }
    var isSpotlightEnabled: Bool { get }
    var selectedMaskStyle: MaskStyle { get }
    var selectedSpotlightSize: SpotlightSize { get }
    var selectedDimmedTransparency: Double { get }
    var overlayShortcut: KeyboardShortcut { get }
    var spotlightShortcut: KeyboardShortcut { get }
    var isOverlayHotKeyAvailable: Bool { get }
    var isSpotlightHotKeyAvailable: Bool { get }

    func statusMenuDidRequestShowMainWindow()
    func statusMenuDidRequestToggle()
    func statusMenuDidRequestToggleSpotlight()
    func statusMenuDidSelectStyle(_ style: MaskStyle)
    func statusMenuDidSelectSize(_ size: SpotlightSize)
    func statusMenuDidChangeDimmedTransparency(_ transparency: Double)
    func statusMenuWillOpen(on screen: NSScreen?)
    func statusMenuDidClose()
}

@MainActor
private final class TransparencyMenuView: NSView {
    private let localizer: Localizer
    private let valueLabel = NSTextField(labelWithString: "")
    let slider = NSSlider(
        value: DimmedTransparency.defaultValue,
        minValue: DimmedTransparency.minimum,
        maxValue: DimmedTransparency.maximum,
        target: nil,
        action: nil
    )

    init(localizer: Localizer) {
        self.localizer = localizer
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: 56))
        valueLabel.font = NSFont.menuFont(ofSize: NSFont.smallSystemFontSize)
        valueLabel.textColor = .secondaryLabelColor
        slider.controlSize = .small
        slider.isContinuous = true
        slider.altIncrementValue = 0.01
        slider.setAccessibilityLabel(localizer.maskTransparency)
        addSubview(valueLabel)
        addSubview(slider)
        setTransparency(DimmedTransparency.defaultValue)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override func layout() {
        super.layout()
        valueLabel.frame = NSRect(x: 20, y: 32, width: 220, height: 18)
        slider.frame = NSRect(x: 18, y: 7, width: 224, height: 22)
    }
    func setTransparency(_ transparency: Double) {
        let value = DimmedTransparency.clamped(transparency)
        slider.doubleValue = value
        valueLabel.stringValue = "\(localizer.maskTransparency): \(Int((value * 100).rounded()))%"
    }
}

@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private weak var delegate: StatusMenuControllerDelegate?
    private var localizer: Localizer
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let toggleItem = NSMenuItem()
    private let spotlightToggleItem = NSMenuItem()
    private let transparencyItem = NSMenuItem()
    private var transparencyView: TransparencyMenuView
    private let overlayHotKeyStatusItem = NSMenuItem()
    private let spotlightHotKeyStatusItem = NSMenuItem()
    private var styleItems: [MaskStyle: NSMenuItem] = [:]
    private var sizeItems: [SpotlightSize: NSMenuItem] = [:]
    private var isTornDown = false

    init(delegate: StatusMenuControllerDelegate, language: AppLanguage) {
        self.delegate = delegate
        localizer = Localizer(language: language)
        transparencyView = TransparencyMenuView(localizer: localizer)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusItem()
        configureMenu()
        refresh()
    }

    func refresh() {
        guard !isTornDown, let delegate else { return }
        toggleItem.title = delegate.isOverlayEnabled ? localizer.disableProtection : localizer.enableProtection
        spotlightToggleItem.state = delegate.isSpotlightEnabled ? .on : .off
        spotlightToggleItem.isEnabled = true
        overlayHotKeyStatusItem.title = shortcutStatus(
            label: localizer.overlayShortcutStatus,
            shortcut: delegate.overlayShortcut,
            available: delegate.isOverlayHotKeyAvailable
        )
        spotlightHotKeyStatusItem.title = shortcutStatus(
            label: localizer.spotlightShortcutStatus,
            shortcut: delegate.spotlightShortcut,
            available: delegate.isSpotlightHotKeyAvailable
        )
        transparencyItem.isHidden = delegate.selectedMaskStyle != .dimmed
        transparencyView.setTransparency(delegate.selectedDimmedTransparency)
        for (style, item) in styleItems { item.state = style == delegate.selectedMaskStyle ? .on : .off }
        for (size, item) in sizeItems { item.state = size == delegate.selectedSpotlightSize ? .on : .off }
        let symbolName = delegate.isOverlayEnabled ? "eye.slash.fill" : "eye.fill"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Secret Screen")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = delegate.isOverlayEnabled ? localizer.appEnabledTooltip : localizer.appDisabledTooltip
    }

    func updateLanguage(_ language: AppLanguage) {
        guard localizer.language != language, !isTornDown else { return }
        localizer = Localizer(language: language)
        transparencyView = TransparencyMenuView(localizer: localizer)
        styleItems.removeAll()
        sizeItems.removeAll()
        menu.removeAllItems()
        configureMenu()
        refresh()
    }

    func tearDown() {
        guard !isTornDown else { return }
        isTornDown = true
        menu.delegate = nil
        statusItem.menu = nil
        NSStatusBar.system.removeStatusItem(statusItem)
    }
    func menuWillOpen(_ menu: NSMenu) {
        delegate?.statusMenuWillOpen(on: statusItem.button?.window?.screen)
        refresh()
    }
    func menuDidClose(_ menu: NSMenu) { delegate?.statusMenuDidClose() }

    private func configureStatusItem() {
        statusItem.button?.setAccessibilityLabel("Secret Screen")
        statusItem.button?.imagePosition = .imageOnly
        statusItem.menu = menu
    }
    private func configureMenu() {
        menu.autoenablesItems = false
        menu.delegate = self
        let showItem = NSMenuItem(title: localizer.openMainWindow, action: #selector(showMainWindow(_:)), keyEquivalent: "")
        showItem.target = self
        menu.addItem(showItem)
        menu.addItem(.separator())
        toggleItem.target = self
        toggleItem.action = #selector(toggleOverlay(_:))
        menu.addItem(toggleItem)
        spotlightToggleItem.title = localizer.mouseSpotlight
        spotlightToggleItem.target = self
        spotlightToggleItem.action = #selector(toggleSpotlight(_:))
        menu.addItem(spotlightToggleItem)
        menu.addItem(.separator())
        let styleHeader = NSMenuItem(title: localizer.maskStyle, action: nil, keyEquivalent: "")
        styleHeader.isEnabled = false
        menu.addItem(styleHeader)
        for style in MaskStyle.allCases {
            let item = NSMenuItem(title: localizer.maskStyleTitle(style), action: #selector(selectStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            item.indentationLevel = 1
            menu.addItem(item)
            styleItems[style] = item
        }
        transparencyView.slider.target = self
        transparencyView.slider.action = #selector(changeDimmedTransparency(_:))
        transparencyItem.view = transparencyView
        menu.addItem(transparencyItem)
        menu.addItem(.separator())
        let sizeHeader = NSMenuItem(title: localizer.spotlightSize, action: nil, keyEquivalent: "")
        sizeHeader.isEnabled = false
        menu.addItem(sizeHeader)
        for size in SpotlightSize.allCases {
            let item = NSMenuItem(title: localizer.spotlightSizeTitle(size), action: #selector(selectSize(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = size.rawValue
            item.indentationLevel = 1
            menu.addItem(item)
            sizeItems[size] = item
        }
        menu.addItem(.separator())
        overlayHotKeyStatusItem.isEnabled = false
        spotlightHotKeyStatusItem.isEnabled = false
        menu.addItem(overlayHotKeyStatusItem)
        menu.addItem(spotlightHotKeyStatusItem)
        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: localizer.quit, action: #selector(quit(_:)), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }
    private func shortcutStatus(label: String, shortcut: KeyboardShortcut, available: Bool) -> String {
        available ? "\(label): \(shortcut.displayText)" : "\(label): \(shortcut.displayText) (\(localizer.unavailable))"
    }
    @objc private func showMainWindow(_ sender: Any?) { delegate?.statusMenuDidRequestShowMainWindow() }
    @objc private func toggleOverlay(_ sender: Any?) { delegate?.statusMenuDidRequestToggle() }
    @objc private func toggleSpotlight(_ sender: Any?) { delegate?.statusMenuDidRequestToggleSpotlight() }
    @objc private func selectStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = MaskStyle(rawValue: raw) else { return }
        delegate?.statusMenuDidSelectStyle(style)
    }
    @objc private func selectSize(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let size = SpotlightSize(rawValue: raw) else { return }
        delegate?.statusMenuDidSelectSize(size)
    }
    @objc private func changeDimmedTransparency(_ sender: NSSlider) {
        let value = DimmedTransparency.clamped(sender.doubleValue)
        transparencyView.setTransparency(value)
        delegate?.statusMenuDidChangeDimmedTransparency(value)
    }
    @objc private func quit(_ sender: Any?) { NSApp.terminate(sender) }
}
