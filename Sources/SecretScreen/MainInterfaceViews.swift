import AppKit
import Carbon.HIToolbox
import SecretScreenCore

@MainActor
final class SettingsControlsView: CardView {
    var onStyleChanged: ((MaskStyle) -> Void)?
    var onSpotlightChanged: ((Bool) -> Void)?
    var onSizeChanged: ((SpotlightSize) -> Void)?
    var onTransparencyChanged: ((Double) -> Void)?

    private let localizer: Localizer
    private let styleControl: NSSegmentedControl
    private let spotlightSwitch = NSSwitch(frame: .zero)
    private let sizeControl: NSSegmentedControl
    private let transparencySlider = NSSlider(
        value: DimmedTransparency.defaultValue,
        minValue: DimmedTransparency.minimum,
        maxValue: DimmedTransparency.maximum,
        target: nil,
        action: nil
    )
    private let transparencyValueLabel = NSTextField(labelWithString: "22%")
    private var transparencyRow: NSGridRow?

    init(localizer: Localizer) {
        self.localizer = localizer
        styleControl = NSSegmentedControl(
            labels: MaskStyle.allCases.map(localizer.maskStyleTitle),
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        sizeControl = NSSegmentedControl(
            labels: SpotlightSize.allCases.map(localizer.spotlightSizeTitle),
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        super.init(frame: .zero)

        let titleLabel = makeLabel(localizer.maskSettings, font: .systemFont(ofSize: 17, weight: .semibold))
        let subtitleLabel = makeLabel(
            localizer.maskSettingsSubtitle,
            font: .systemFont(ofSize: 12),
            color: .secondaryLabelColor
        )

        styleControl.segmentStyle = .rounded
        styleControl.target = self
        styleControl.action = #selector(styleDidChange(_:))
        styleControl.setAccessibilityLabel(localizer.maskStyle)
        styleControl.widthAnchor.constraint(greaterThanOrEqualToConstant: 430).isActive = true

        spotlightSwitch.target = self
        spotlightSwitch.action = #selector(spotlightDidChange(_:))
        spotlightSwitch.setAccessibilityLabel(localizer.mouseSpotlight)

        sizeControl.segmentStyle = .rounded
        sizeControl.target = self
        sizeControl.action = #selector(sizeDidChange(_:))
        sizeControl.setAccessibilityLabel(localizer.spotlightSize)
        sizeControl.widthAnchor.constraint(greaterThanOrEqualToConstant: 330).isActive = true

        let warningLabel = makeLabel(
            localizer.spotlightWarning,
            font: .systemFont(ofSize: 11),
            color: .systemOrange
        )
        warningLabel.maximumNumberOfLines = 0

        transparencySlider.isContinuous = true
        transparencySlider.altIncrementValue = 0.01
        transparencySlider.target = self
        transparencySlider.action = #selector(transparencyDidChange(_:))
        transparencySlider.setAccessibilityLabel(localizer.maskTransparency)
        transparencySlider.widthAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true
        transparencyValueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        transparencyValueLabel.alignment = .right
        transparencyValueLabel.widthAnchor.constraint(equalToConstant: 48).isActive = true
        let transparencyStack = NSStackView(views: [transparencySlider, transparencyValueLabel])
        transparencyStack.orientation = .horizontal
        transparencyStack.alignment = .centerY
        transparencyStack.spacing = 12

        let spotlightControlStack = NSStackView(views: [spotlightSwitch, NSView()])
        spotlightControlStack.orientation = .horizontal
        spotlightControlStack.alignment = .centerY

        let grid = NSGridView(views: [
            [makeRowLabel(localizer.maskStyle), styleControl],
            [makeRowLabel(localizer.mouseSpotlight), spotlightControlStack],
            [NSView(), warningLabel],
            [makeRowLabel(localizer.spotlightSize), sizeControl],
            [makeRowLabel(localizer.maskTransparency), transparencyStack],
        ])
        grid.rowSpacing = 13
        grid.columnSpacing = 28
        grid.column(at: 0).xPlacement = .leading
        grid.column(at: 1).xPlacement = .fill
        grid.row(at: 2).topPadding = -7
        transparencyRow = grid.row(at: 4)
        for rowIndex in 0..<grid.numberOfRows {
            grid.row(at: rowIndex).yPlacement = .center
        }

        let stack = NSStackView(views: [titleLabel, subtitleLabel, grid])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.setCustomSpacing(20, after: subtitleLabel)
        addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
            grid.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func refresh(with state: AppPresentationState) {
        styleControl.selectedSegment = MaskStyle.allCases.firstIndex(of: state.maskStyle) ?? 0
        spotlightSwitch.state = state.isSpotlightEnabled ? .on : .off
        spotlightSwitch.isEnabled = true
        sizeControl.selectedSegment = SpotlightSize.allCases.firstIndex(of: state.spotlightSize) ?? 1
        transparencySlider.doubleValue = state.dimmedTransparency
        transparencyValueLabel.stringValue = percentageText(state.dimmedTransparency)
        transparencyRow?.isHidden = !state.isDimmedTransparencyVisible
    }

    @objc private func styleDidChange(_ sender: NSSegmentedControl) {
        guard MaskStyle.allCases.indices.contains(sender.selectedSegment) else { return }
        onStyleChanged?(MaskStyle.allCases[sender.selectedSegment])
    }
    @objc private func spotlightDidChange(_ sender: NSSwitch) { onSpotlightChanged?(sender.state == .on) }
    @objc private func sizeDidChange(_ sender: NSSegmentedControl) {
        guard SpotlightSize.allCases.indices.contains(sender.selectedSegment) else { return }
        onSizeChanged?(SpotlightSize.allCases[sender.selectedSegment])
    }
    @objc private func transparencyDidChange(_ sender: NSSlider) {
        let value = DimmedTransparency.clamped(sender.doubleValue)
        transparencyValueLabel.stringValue = percentageText(value)
        onTransparencyChanged?(value)
    }
}

@MainActor
final class ProtectedDisplaysCardView: CardView {
    var onSelectionChanged: ((String, Bool) -> Bool)?

    private let localizer: Localizer
    private let rowsStack = NSStackView()
    private var displays: [ProtectedDisplayOption] = []

    init(localizer: Localizer) {
        self.localizer = localizer
        super.init(frame: .zero)

        let titleLabel = makeLabel(
            localizer.protectedDisplays,
            font: .systemFont(ofSize: 17, weight: .semibold)
        )
        let subtitleLabel = makeLabel(
            localizer.protectedDisplaysSubtitle,
            font: .systemFont(ofSize: 12),
            color: .secondaryLabelColor
        )
        subtitleLabel.maximumNumberOfLines = 0

        rowsStack.orientation = .vertical
        rowsStack.alignment = .leading
        rowsStack.spacing = 0

        let stack = NSStackView(views: [titleLabel, subtitleLabel, rowsStack])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.setCustomSpacing(14, after: subtitleLabel)
        addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
            rowsStack.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func refresh(with displays: [ProtectedDisplayOption]) {
        guard self.displays != displays else { return }
        self.displays = displays
        rebuildRows()
    }

    @objc private func selectionDidChange(_ sender: NSButton) {
        guard let identifier = sender.identifier?.rawValue else { return }
        let enabled = sender.state == .on
        if onSelectionChanged?(identifier, enabled) != true {
            sender.state = enabled ? .off : .on
        }
    }

    private func rebuildRows() {
        for view in rowsStack.arrangedSubviews {
            rowsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let selectedCount = displays.lazy.filter(\.isSelected).count
        for (index, display) in displays.enumerated() {
            if index > 0 {
                let separator = NSBox(frame: .zero)
                separator.boxType = .separator
                rowsStack.addArrangedSubview(separator)
                separator.widthAnchor.constraint(equalTo: rowsStack.widthAnchor).isActive = true
            }

            let icon = NSImageView(
                image: NSImage(
                    systemSymbolName: "display",
                    accessibilityDescription: display.name
                ) ?? NSImage()
            )
            icon.contentTintColor = .systemBlue
            icon.imageScaling = .scaleProportionallyUpOrDown
            icon.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 25),
                icon.heightAnchor.constraint(equalToConstant: 25),
            ])

            let nameLabel = makeLabel(
                display.name,
                font: .systemFont(ofSize: 14, weight: .medium)
            )
            var detail = "\(display.pixelWidth) × \(display.pixelHeight)"
            if display.isMain {
                detail = "\(localizer.mainDisplay) · \(detail)"
            }
            let detailLabel = makeLabel(
                detail,
                font: .systemFont(ofSize: 11),
                color: .secondaryLabelColor
            )
            let textStack = NSStackView(views: [nameLabel, detailLabel])
            textStack.orientation = .vertical
            textStack.alignment = .leading
            textStack.spacing = 3

            let checkbox = NSButton(
                checkboxWithTitle: "",
                target: self,
                action: #selector(selectionDidChange(_:))
            )
            checkbox.identifier = NSUserInterfaceItemIdentifier(display.identifier)
            checkbox.state = display.isSelected ? .on : .off
            checkbox.isEnabled = !(display.isSelected && selectedCount <= 1)
            checkbox.setAccessibilityLabel(
                localizer.protectDisplayAccessibility(display.name)
            )

            let row = NSStackView(views: [icon, textStack, NSView(), checkbox])
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 12
            rowsStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: rowsStack.widthAnchor).isActive = true
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        }
    }
}

@MainActor
final class StatusCardView: CardView {
    var onOverlayChanged: ((Bool) -> Void)?
    private let localizer: Localizer
    private let stateLabel = NSTextField(labelWithString: "")
    private let toggle = NSSwitch(frame: .zero)

    init(localizer: Localizer) {
        self.localizer = localizer
        super.init(frame: .zero)
        let iconView = NSImageView(image: AppIconFactory.makeImage(size: 58))
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.setAccessibilityLabel("Secret Screen")
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 58),
            iconView.heightAnchor.constraint(equalToConstant: 58),
        ])
        let titleLabel = makeLabel(localizer.privacyProtection, font: .systemFont(ofSize: 22, weight: .semibold))
        stateLabel.font = .systemFont(ofSize: 14, weight: .medium)
        let textStack = NSStackView(views: [titleLabel, stateLabel])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 4
        toggle.target = self
        toggle.action = #selector(toggleDidChange(_:))
        toggle.setAccessibilityLabel(localizer.toggleOverlayAccessibility)
        toggle.controlSize = .large
        let stack = NSStackView(views: [iconView, textStack, NSView(), toggle])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 16
        addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 18),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func refresh(with state: AppPresentationState) {
        toggle.state = state.isOverlayEnabled ? .on : .off
        stateLabel.stringValue = state.isOverlayEnabled ? localizer.enabled : localizer.disabled
        stateLabel.textColor = state.isOverlayEnabled ? .systemBlue : .secondaryLabelColor
    }
    @objc private func toggleDidChange(_ sender: NSSwitch) { onOverlayChanged?(sender.state == .on) }
}

@MainActor
final class OverviewPageView: PageShellView {
    let statusCard: StatusCardView
    let preview = EffectPreviewView(frame: .zero)
    let settings: SettingsControlsView
    let protectedDisplays: ProtectedDisplaysCardView

    init(localizer: Localizer) {
        statusCard = StatusCardView(localizer: localizer)
        settings = SettingsControlsView(localizer: localizer)
        protectedDisplays = ProtectedDisplaysCardView(localizer: localizer)
        super.init(frame: .zero)
        addFullWidthView(statusCard)
        contentStack.addArrangedSubview(makeLabel(localizer.effectPreview, font: .systemFont(ofSize: 17, weight: .semibold)))
        preview.heightAnchor.constraint(equalToConstant: 300).isActive = true
        addFullWidthView(preview)
        addFullWidthView(settings)
        addFullWidthView(protectedDisplays)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    func refresh(with state: AppPresentationState) {
        statusCard.refresh(with: state)
        preview.refresh(with: state)
        settings.refresh(with: state)
        protectedDisplays.refresh(with: state.protectedDisplays)
    }
}

@MainActor
final class ShortcutsPageView: PageShellView {
    var onShortcutChanged: ((ShortcutAction, KeyboardShortcut) -> ShortcutUpdateResult)?
    private let overlayCard: ShortcutCardView
    private let spotlightCard: ShortcutCardView

    init(localizer: Localizer) {
        overlayCard = ShortcutCardView(
            localizer: localizer,
            action: .overlayToggle,
            symbolName: "eye.slash",
            title: localizer.overlayShortcutTitle
        )
        spotlightCard = ShortcutCardView(
            localizer: localizer,
            action: .spotlightToggle,
            symbolName: "viewfinder",
            title: localizer.spotlightShortcutTitle
        )
        super.init(frame: .zero)
        addHeader(title: localizer.shortcuts, subtitle: localizer.shortcutsSubtitle)
        addFullWidthView(overlayCard)
        addFullWidthView(spotlightCard)
        overlayCard.onShortcutChanged = { [weak self] shortcut in
            self?.onShortcutChanged?(.overlayToggle, shortcut) ?? .unavailable
        }
        spotlightCard.onShortcutChanged = { [weak self] shortcut in
            self?.onShortcutChanged?(.spotlightToggle, shortcut) ?? .unavailable
        }
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    func refresh(with state: AppPresentationState) {
        overlayCard.refresh(shortcut: state.overlayShortcut, available: state.isOverlayShortcutAvailable)
        spotlightCard.refresh(shortcut: state.spotlightShortcut, available: state.isSpotlightShortcutAvailable)
    }
}

@MainActor
final class AppSettingsPageView: PageShellView {
    var onLaunchAtLoginChanged: ((Bool) -> LaunchAtLoginUpdateResult)?
    var onThemeChanged: ((AppTheme) -> Void)?
    var onLanguageChanged: ((AppLanguage) -> Void)?
    private let localizer: Localizer
    private let launchAtLoginSwitch = NSSwitch(frame: .zero)
    private let launchAtLoginStatusLabel = NSTextField(labelWithString: "")
    private let themeControl: NSSegmentedControl
    private let languageControl: NSSegmentedControl
    private let themeOptions: [AppTheme] = [.light, .dark, .system]

    init(localizer: Localizer) {
        self.localizer = localizer
        themeControl = NSSegmentedControl(
            labels: [localizer.lightTheme, localizer.darkTheme, localizer.systemTheme],
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        languageControl = NSSegmentedControl(
            labels: [localizer.chinese, localizer.english],
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        super.init(frame: .zero)
        addHeader(title: localizer.settings, subtitle: localizer.settingsSubtitle)
        launchAtLoginSwitch.target = self
        launchAtLoginSwitch.action = #selector(launchAtLoginDidChange(_:))
        launchAtLoginSwitch.setAccessibilityLabel(localizer.launchAtLogin)
        launchAtLoginStatusLabel.font = .systemFont(ofSize: 11)
        launchAtLoginStatusLabel.maximumNumberOfLines = 0
        launchAtLoginStatusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        launchAtLoginStatusLabel.isHidden = true
        themeControl.target = self
        themeControl.action = #selector(themeDidChange(_:))
        themeControl.setAccessibilityLabel(localizer.theme)
        themeControl.segmentStyle = .rounded
        themeControl.setWidth(92, forSegment: 0)
        themeControl.setWidth(92, forSegment: 1)
        themeControl.setWidth(112, forSegment: 2)
        themeControl.widthAnchor.constraint(equalToConstant: 296).isActive = true
        languageControl.target = self
        languageControl.action = #selector(languageDidChange(_:))
        languageControl.setAccessibilityLabel(localizer.languageTitle)
        languageControl.segmentStyle = .rounded
        languageControl.setWidth(110, forSegment: 0)
        languageControl.setWidth(110, forSegment: 1)
        languageControl.widthAnchor.constraint(equalToConstant: 220).isActive = true

        addFullWidthView(makeLaunchAtLoginCard())
        addFullWidthView(makeSettingCard(title: localizer.theme, control: themeControl))
        addFullWidthView(makeSettingCard(title: localizer.languageTitle, control: languageControl))
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    func refresh(with state: AppPresentationState) {
        launchAtLoginSwitch.state = state.isLaunchAtLoginEnabled ? .on : .off
        if state.isLaunchAtLoginEnabled {
            hideLaunchAtLoginStatus()
        } else if state.launchAtLoginRequiresApproval {
            showLaunchAtLoginStatus(localizer.launchAtLoginRequiresApproval, color: .systemOrange)
        } else if launchAtLoginStatusLabel.textColor != .systemRed {
            hideLaunchAtLoginStatus()
        }
        themeControl.selectedSegment = themeOptions.firstIndex(of: state.appTheme) ?? 2
        languageControl.selectedSegment = AppLanguage.allCases.firstIndex(of: state.appLanguage) ?? 0
    }
    @objc private func themeDidChange(_ sender: NSSegmentedControl) {
        guard themeOptions.indices.contains(sender.selectedSegment) else { return }
        onThemeChanged?(themeOptions[sender.selectedSegment])
    }
    @objc private func languageDidChange(_ sender: NSSegmentedControl) {
        guard AppLanguage.allCases.indices.contains(sender.selectedSegment) else { return }
        onLanguageChanged?(AppLanguage.allCases[sender.selectedSegment])
    }

    @objc private func launchAtLoginDidChange(_ sender: NSSwitch) {
        let result = onLaunchAtLoginChanged?(sender.state == .on) ?? .unavailable
        switch result {
        case .success:
            hideLaunchAtLoginStatus()
        case .requiresApproval:
            showLaunchAtLoginStatus(localizer.launchAtLoginRequiresApproval, color: .systemOrange)
        case .unavailable:
            showLaunchAtLoginStatus(localizer.launchAtLoginUnavailable, color: .systemRed)
        }
    }

    private func makeLaunchAtLoginCard() -> CardView {
        let card = CardView(frame: .zero)
        let titleLabel = makeLabel(localizer.launchAtLogin, font: .systemFont(ofSize: 15, weight: .medium))
        let descriptionLabel = makeLabel(
            localizer.launchAtLoginDescription,
            font: .systemFont(ofSize: 12),
            color: .secondaryLabelColor
        )
        descriptionLabel.maximumNumberOfLines = 0
        let textStack = NSStackView(views: [titleLabel, descriptionLabel, launchAtLoginStatusLabel])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 5
        let stack = NSStackView(views: [textStack, NSView(), launchAtLoginSwitch])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 18
        card.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])
        return card
    }

    private func showLaunchAtLoginStatus(_ text: String, color: NSColor) {
        launchAtLoginStatusLabel.stringValue = text
        launchAtLoginStatusLabel.textColor = color
        launchAtLoginStatusLabel.isHidden = false
    }

    private func hideLaunchAtLoginStatus() {
        launchAtLoginStatusLabel.stringValue = ""
        launchAtLoginStatusLabel.isHidden = true
    }

    private func makeSettingCard(title: String, control: NSView) -> CardView {
        let card = CardView(frame: .zero)
        let titleLabel = makeLabel(title, font: .systemFont(ofSize: 15, weight: .medium))
        let stack = NSStackView(views: [titleLabel, NSView(), control])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 18
        card.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
        ])
        return card
    }
}

enum LaunchAtLoginUpdateResult {
    case success
    case requiresApproval
    case unavailable
}

enum SoftwareUpdateViewState {
    case idle
    case checking
    case downloading(version: String)
    case downloaded(version: String)
    case upToDate(version: String)
    case available(version: String)
    case failed(message: String)
}

@MainActor
final class AboutPageView: PageShellView {
    var onCheckForUpdates: (() -> Void)?

    private let localizer: Localizer
    private let updateStatusLabel = NSTextField(labelWithString: "")
    private let updateButton = NSButton(frame: .zero)

    init(localizer: Localizer) {
        self.localizer = localizer
        super.init(frame: .zero)
        let icon = NSImageView(image: AppIconFactory.makeImage(size: 104))
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 104),
            icon.heightAnchor.constraint(equalToConstant: 104),
        ])
        contentStack.addArrangedSubview(icon)
        contentStack.addArrangedSubview(makeLabel("Secret Screen", font: .systemFont(ofSize: 28, weight: .bold)))
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let versionLabel = makeLabel("\(localizer.version) \(version)", font: .systemFont(ofSize: 13), color: .secondaryLabelColor)
        contentStack.addArrangedSubview(versionLabel)
        contentStack.setCustomSpacing(26, after: versionLabel)

        let updateCard = CardView(frame: .zero)
        let updateTitle = makeLabel(localizer.softwareUpdate, font: .systemFont(ofSize: 16, weight: .semibold))
        updateStatusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        updateStatusLabel.maximumNumberOfLines = 2
        let updateTextStack = NSStackView(views: [updateTitle, updateStatusLabel])
        updateTextStack.orientation = .vertical
        updateTextStack.alignment = .leading
        updateTextStack.spacing = 5

        updateButton.bezelStyle = .rounded
        updateButton.controlSize = .large
        updateButton.target = self
        updateButton.action = #selector(checkForUpdates(_:))
        updateButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 126).isActive = true
        let updateStack = NSStackView(views: [updateTextStack, NSView(), updateButton])
        updateStack.orientation = .horizontal
        updateStack.alignment = .centerY
        updateStack.spacing = 20
        updateCard.addSubview(updateStack)
        updateStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            updateStack.leadingAnchor.constraint(equalTo: updateCard.leadingAnchor, constant: 22),
            updateStack.trailingAnchor.constraint(equalTo: updateCard.trailingAnchor, constant: -22),
            updateStack.topAnchor.constraint(equalTo: updateCard.topAnchor, constant: 18),
            updateStack.bottomAnchor.constraint(equalTo: updateCard.bottomAnchor, constant: -18),
        ])
        addFullWidthView(updateCard)
        setUpdateState(.idle)

        let descriptionCard = CardView(frame: .zero)
        let description = makeLabel(localizer.aboutDescription, font: .systemFont(ofSize: 14))
        description.maximumNumberOfLines = 0
        description.lineBreakMode = .byWordWrapping
        descriptionCard.addSubview(description)
        description.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            description.leadingAnchor.constraint(equalTo: descriptionCard.leadingAnchor, constant: 22),
            description.trailingAnchor.constraint(equalTo: descriptionCard.trailingAnchor, constant: -22),
            description.topAnchor.constraint(equalTo: descriptionCard.topAnchor, constant: 20),
            description.bottomAnchor.constraint(equalTo: descriptionCard.bottomAnchor, constant: -20),
        ])
        addFullWidthView(descriptionCard)

        let boundaryCard = CardView(frame: .zero)
        let boundaryTitle = makeLabel(localizer.privacyBoundary, font: .systemFont(ofSize: 16, weight: .semibold))
        let boundary = makeLabel(localizer.privacyBoundaryText, font: .systemFont(ofSize: 13), color: .secondaryLabelColor)
        boundary.maximumNumberOfLines = 0
        boundary.lineBreakMode = .byWordWrapping
        let stack = NSStackView(views: [boundaryTitle, boundary])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        boundaryCard.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: boundaryCard.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: boundaryCard.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: boundaryCard.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: boundaryCard.bottomAnchor, constant: -20),
        ])
        addFullWidthView(boundaryCard)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setUpdateState(_ state: SoftwareUpdateViewState) {
        switch state {
        case .idle:
            updateStatusLabel.stringValue = ""
            updateStatusLabel.isHidden = true
            updateStatusLabel.textColor = .secondaryLabelColor
            updateButton.title = localizer.checkForUpdates
            updateButton.isEnabled = true
        case .checking:
            updateStatusLabel.isHidden = false
            updateStatusLabel.stringValue = localizer.checkingForUpdates
            updateStatusLabel.textColor = .secondaryLabelColor
            updateButton.title = localizer.checking
            updateButton.isEnabled = false
        case let .downloading(version):
            updateStatusLabel.isHidden = false
            updateStatusLabel.stringValue = localizer.downloadingUpdate(version)
            updateStatusLabel.textColor = .secondaryLabelColor
            updateButton.title = localizer.downloading
            updateButton.isEnabled = false
        case let .downloaded(version):
            updateStatusLabel.isHidden = false
            updateStatusLabel.stringValue = localizer.updateDownloaded(version)
            updateStatusLabel.textColor = .systemGreen
            updateButton.title = localizer.installAndRelaunch
            updateButton.isEnabled = true
        case let .upToDate(version):
            updateStatusLabel.isHidden = false
            updateStatusLabel.stringValue = localizer.upToDate(version)
            updateStatusLabel.textColor = .systemGreen
            updateButton.title = localizer.checkAgain
            updateButton.isEnabled = true
        case let .available(version):
            updateStatusLabel.isHidden = false
            updateStatusLabel.stringValue = localizer.updateAvailable(version)
            updateStatusLabel.textColor = .systemBlue
            updateButton.title = localizer.checkAgain
            updateButton.isEnabled = true
        case let .failed(message):
            updateStatusLabel.isHidden = false
            updateStatusLabel.stringValue = message
            updateStatusLabel.textColor = .systemRed
            updateButton.title = localizer.retry
            updateButton.isEnabled = true
        }
    }

    @objc private func checkForUpdates(_ sender: Any?) {
        onCheckForUpdates?()
    }
}

@MainActor
private final class ShortcutCardView: CardView {
    var onShortcutChanged: ((KeyboardShortcut) -> ShortcutUpdateResult)?
    private let localizer: Localizer
    private let action: ShortcutAction
    private let statusLabel = NSTextField(labelWithString: "")
    private let recorder: ShortcutRecorderControl

    init(localizer: Localizer, action: ShortcutAction, symbolName: String, title: String) {
        self.localizer = localizer
        self.action = action
        recorder = ShortcutRecorderControl(localizer: localizer, accessibilityLabel: title)
        super.init(frame: .zero)
        let symbol = NSImageView(image: NSImage(systemSymbolName: symbolName, accessibilityDescription: title) ?? NSImage())
        symbol.contentTintColor = .systemBlue
        symbol.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 24, weight: .medium)
        symbol.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            symbol.widthAnchor.constraint(equalToConstant: 36),
            symbol.heightAnchor.constraint(equalToConstant: 36),
        ])
        let titleLabel = makeLabel(title, font: .systemFont(ofSize: 15, weight: .medium))
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.maximumNumberOfLines = 2
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let textStack = NSStackView(views: [titleLabel, statusLabel])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 4
        recorder.widthAnchor.constraint(equalToConstant: 150).isActive = true
        recorder.heightAnchor.constraint(equalToConstant: 34).isActive = true
        recorder.onCapture = { [weak self] shortcut in self?.captured(shortcut) }
        recorder.onInvalid = { [weak self] in self?.showError(self?.localizer.shortcutInvalid ?? "") }
        let resetButton = NSButton(title: localizer.resetDefault, target: self, action: #selector(resetShortcut(_:)))
        resetButton.bezelStyle = .rounded
        let stack = NSStackView(views: [symbol, textStack, NSView(), recorder, resetButton])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 12
        addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 18),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
        ])
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func refresh(shortcut: KeyboardShortcut, available: Bool) {
        recorder.shortcut = shortcut
        if !statusLabel.hasErrorMessage {
            statusLabel.stringValue = available ? localizer.shortcutRegistered : localizer.shortcutUnavailable
            statusLabel.textColor = available ? .systemGreen : .systemOrange
        }
    }

    private func captured(_ shortcut: KeyboardShortcut) {
        applyResult(onShortcutChanged?(shortcut) ?? .unavailable)
    }
    @objc private func resetShortcut(_ sender: Any?) {
        applyResult(onShortcutChanged?(action.defaultShortcut) ?? .unavailable)
    }
    private func applyResult(_ result: ShortcutUpdateResult) {
        switch result {
        case .success:
            statusLabel.hasErrorMessage = false
            statusLabel.stringValue = localizer.shortcutRegistered
            statusLabel.textColor = .systemGreen
        case .invalid:
            showError(localizer.shortcutInvalid)
        case .conflictsWithOtherAction:
            showError(localizer.shortcutConflict)
        case .unavailable:
            showError(localizer.shortcutSystemConflict)
        }
    }
    private func showError(_ text: String) {
        statusLabel.stringValue = text
        statusLabel.textColor = .systemRed
        statusLabel.hasErrorMessage = true
    }
}

@MainActor
private final class ShortcutRecorderControl: NSControl {
    var onCapture: ((KeyboardShortcut) -> Void)?
    var onInvalid: (() -> Void)?
    var shortcut: KeyboardShortcut = .defaultOverlayToggle {
        didSet {
            if !isRecording {
                setAccessibilityValue(shortcut.displayText)
            }
            needsDisplay = true
        }
    }
    private let localizer: Localizer
    private var isRecording = false
    private var pendingKeyCode: UInt32?
    private var pendingKeyLabel: String?
    private var pendingModifiers: ShortcutModifiers = []
    private var outsideClickMonitor: Any?
    private var isCancelling = false

    init(localizer: Localizer, accessibilityLabel: String) {
        self.localizer = localizer
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(accessibilityLabel)
        setAccessibilityValue(shortcut.displayText)
        setAccessibilityHelp(localizer.shortcutEscapeHint)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override var acceptsFirstResponder: Bool { true }
    override func becomeFirstResponder() -> Bool { needsDisplay = true; return true }
    override func resignFirstResponder() -> Bool {
        finishRecording(commit: !isCancelling)
        return true
    }
    override func mouseDown(with event: NSEvent) {
        beginRecording()
    }
    override func accessibilityPerformPress() -> Bool {
        beginRecording()
        return true
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) {
            isCancelling = true
            window?.makeFirstResponder(nil)
            return
        }
        guard isRecording, let label = Self.keyLabel(for: event), !label.isEmpty else { return }
        pendingKeyCode = UInt32(event.keyCode)
        pendingKeyLabel = label
        pendingModifiers = ShortcutModifiers(event.modifierFlags)
        updatePendingDisplay()
    }
    override func flagsChanged(with event: NSEvent) {
        guard isRecording, pendingKeyLabel == nil else { return }
        pendingModifiers = ShortcutModifiers(event.modifierFlags)
        updatePendingDisplay()
    }
    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: 7, yRadius: 7)
        (isRecording ? NSColor.selectedControlColor.withAlphaComponent(0.15) : NSColor.controlBackgroundColor).setFill()
        path.fill()
        (isRecording ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        path.lineWidth = isRecording ? 2 : 1
        path.stroke()
        let pendingText = pendingModifiers.displayText + (pendingKeyLabel ?? "")
        let text = isRecording
            ? (pendingText.isEmpty ? localizer.pressShortcut : pendingText)
            : shortcut.displayText
        let isShowingKeys = isRecording && !pendingText.isEmpty
        let attributes: [NSAttributedString.Key: Any] = [
            .font: isShowingKeys || !isRecording
                ? NSFont.monospacedSystemFont(ofSize: 16, weight: .semibold)
                : NSFont.systemFont(ofSize: 12),
            .foregroundColor: isShowingKeys || !isRecording ? NSColor.labelColor : NSColor.secondaryLabelColor,
        ]
        let size = text.size(withAttributes: attributes)
        text.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2), withAttributes: attributes)
        if window?.firstResponder === self { NSFocusRingPlacement.only.set() }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil, isRecording {
            isCancelling = true
            finishRecording(commit: false)
        }
        super.viewWillMove(toWindow: newWindow)
    }

    private func beginRecording() {
        guard window?.makeFirstResponder(self) == true else { return }
        isRecording = true
        isCancelling = false
        pendingKeyCode = nil
        pendingKeyLabel = nil
        pendingModifiers = []
        installOutsideClickMonitor()
        updatePendingDisplay()
    }

    private func finishRecording(commit: Bool) {
        guard isRecording else { return }
        isRecording = false
        removeOutsideClickMonitor()
        defer {
            isCancelling = false
            pendingKeyCode = nil
            pendingKeyLabel = nil
            pendingModifiers = []
            setAccessibilityValue(shortcut.displayText)
            needsDisplay = true
        }
        guard commit else { return }
        guard let keyCode = pendingKeyCode, let keyLabel = pendingKeyLabel else {
            onInvalid?()
            return
        }
        let candidate = KeyboardShortcut(
            keyCode: keyCode,
            modifiers: pendingModifiers,
            keyLabel: keyLabel
        )
        guard candidate.isValid else {
            onInvalid?()
            return
        }
        onCapture?(candidate)
    }

    private func updatePendingDisplay() {
        let value = pendingModifiers.displayText + (pendingKeyLabel ?? "")
        setAccessibilityValue(value.isEmpty ? localizer.pressShortcut : value)
        needsDisplay = true
    }

    private func installOutsideClickMonitor() {
        guard outsideClickMonitor == nil else { return }
        outsideClickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.isRecording else { return }
                let isInsideRecorder: Bool
                if event.window === self.window {
                    let location = self.convert(event.locationInWindow, from: nil)
                    isInsideRecorder = self.bounds.contains(location)
                } else {
                    isInsideRecorder = false
                }
                if !isInsideRecorder {
                    self.window?.makeFirstResponder(nil)
                }
            }
            return event
        }
    }

    private func removeOutsideClickMonitor() {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
    }

    private static func keyLabel(for event: NSEvent) -> String? {
        let special: [UInt16: String] = [
            UInt16(kVK_Space): "Space", UInt16(kVK_Return): "↩", UInt16(kVK_Tab): "⇥",
            UInt16(kVK_Delete): "⌫", UInt16(kVK_ForwardDelete): "⌦",
            UInt16(kVK_LeftArrow): "←", UInt16(kVK_RightArrow): "→",
            UInt16(kVK_UpArrow): "↑", UInt16(kVK_DownArrow): "↓",
            UInt16(kVK_Home): "Home", UInt16(kVK_End): "End",
            UInt16(kVK_PageUp): "PageUp", UInt16(kVK_PageDown): "PageDown",
            UInt16(kVK_F1): "F1", UInt16(kVK_F2): "F2", UInt16(kVK_F3): "F3", UInt16(kVK_F4): "F4",
            UInt16(kVK_F5): "F5", UInt16(kVK_F6): "F6", UInt16(kVK_F7): "F7", UInt16(kVK_F8): "F8",
            UInt16(kVK_F9): "F9", UInt16(kVK_F10): "F10", UInt16(kVK_F11): "F11", UInt16(kVK_F12): "F12",
        ]
        if let value = special[event.keyCode] { return value }
        return event.charactersIgnoringModifiers?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}

private extension ShortcutModifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        var value: ShortcutModifiers = []
        if flags.contains(.command) { value.insert(.command) }
        if flags.contains(.option) { value.insert(.option) }
        if flags.contains(.control) { value.insert(.control) }
        if flags.contains(.shift) { value.insert(.shift) }
        self = value
    }
}

private extension NSTextField {
    var hasErrorMessage: Bool {
        get { (identifier?.rawValue == "ShortcutError") }
        set { identifier = newValue ? NSUserInterfaceItemIdentifier("ShortcutError") : nil }
    }
}

@MainActor
class PageShellView: NSView {
    let contentStack = NSStackView()
    private let documentView = FlippedView(frame: .zero)
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        let scrollView = NSScrollView(frame: .zero)
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.documentView = documentView
        addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        documentView.translatesAutoresizingMaskIntoConstraints = false
        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 16
        documentView.addSubview(contentStack)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            documentView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            contentStack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor, constant: 26),
            contentStack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor, constant: -26),
            contentStack.topAnchor.constraint(equalTo: documentView.topAnchor, constant: 26),
            contentStack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor, constant: -26),
        ])
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    func addHeader(title: String, subtitle: String) {
        let titleLabel = makeLabel(title, font: .systemFont(ofSize: 28, weight: .bold))
        let subtitleLabel = makeLabel(subtitle, font: .systemFont(ofSize: 13), color: .secondaryLabelColor)
        contentStack.addArrangedSubview(titleLabel)
        contentStack.addArrangedSubview(subtitleLabel)
        contentStack.setCustomSpacing(22, after: subtitleLabel)
    }
    func addFullWidthView(_ view: NSView) {
        contentStack.addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true
    }
}

@MainActor
class CardView: NSView {
    override init(frame frameRect: NSRect) { super.init(frame: frameRect); wantsLayer = true; updateColors() }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateColors() }
    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
            layer?.cornerRadius = 13
            layer?.borderWidth = 1
            layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.62).cgColor
        }
    }
}

@MainActor private final class FlippedView: NSView { override var isFlipped: Bool { true } }
@MainActor private func makeRowLabel(_ text: String) -> NSTextField {
    let label = makeLabel(text, font: .systemFont(ofSize: 14, weight: .medium))
    label.widthAnchor.constraint(equalToConstant: 132).isActive = true
    return label
}
@MainActor func makeLabel(_ text: String, font: NSFont, color: NSColor = .labelColor) -> NSTextField {
    let label = NSTextField(labelWithString: text)
    label.font = font
    label.textColor = color
    label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return label
}
private func percentageText(_ value: Double) -> String { "\(Int((DimmedTransparency.clamped(value) * 100).rounded()))%" }
