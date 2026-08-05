public struct ProtectedDisplayOption: Equatable, Sendable {
    public let identifier: String
    public let name: String
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let isMain: Bool
    public let isSelected: Bool

    public init(
        identifier: String,
        name: String,
        pixelWidth: Int,
        pixelHeight: Int,
        isMain: Bool,
        isSelected: Bool
    ) {
        self.identifier = identifier
        self.name = name
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.isMain = isMain
        self.isSelected = isSelected
    }
}

public struct AppPresentationState: Equatable, Sendable {
    public let isOverlayEnabled: Bool
    public let maskStyle: MaskStyle
    public let spotlightSize: SpotlightSize
    public let isSpotlightEnabled: Bool
    public let dimmedTransparency: Double
    public let appTheme: AppTheme
    public let appLanguage: AppLanguage
    public let overlayShortcut: KeyboardShortcut
    public let spotlightShortcut: KeyboardShortcut
    public let isLaunchAtLoginEnabled: Bool
    public let launchAtLoginRequiresApproval: Bool
    public let isOverlayShortcutAvailable: Bool
    public let isSpotlightShortcutAvailable: Bool
    public let protectedDisplays: [ProtectedDisplayOption]

    public init(
        isOverlayEnabled: Bool,
        maskStyle: MaskStyle,
        spotlightSize: SpotlightSize,
        isSpotlightEnabled: Bool,
        dimmedTransparency: Double,
        appTheme: AppTheme = .system,
        appLanguage: AppLanguage = .chinese,
        overlayShortcut: KeyboardShortcut = .defaultOverlayToggle,
        spotlightShortcut: KeyboardShortcut = .defaultSpotlightToggle,
        isLaunchAtLoginEnabled: Bool = false,
        launchAtLoginRequiresApproval: Bool = false,
        isOverlayShortcutAvailable: Bool,
        isSpotlightShortcutAvailable: Bool,
        protectedDisplays: [ProtectedDisplayOption] = []
    ) {
        self.isOverlayEnabled = isOverlayEnabled
        self.maskStyle = maskStyle
        self.spotlightSize = spotlightSize
        self.isSpotlightEnabled = isSpotlightEnabled
        self.dimmedTransparency = DimmedTransparency.clamped(dimmedTransparency)
        self.appTheme = appTheme
        self.appLanguage = appLanguage
        self.overlayShortcut = overlayShortcut
        self.spotlightShortcut = spotlightShortcut
        self.isLaunchAtLoginEnabled = isLaunchAtLoginEnabled
        self.launchAtLoginRequiresApproval = launchAtLoginRequiresApproval
        self.isOverlayShortcutAvailable = isOverlayShortcutAvailable
        self.isSpotlightShortcutAvailable = isSpotlightShortcutAvailable
        self.protectedDisplays = protectedDisplays
    }

    public var isSpotlightControlEnabled: Bool {
        true
    }

    public var isDimmedTransparencyVisible: Bool {
        maskStyle == .dimmed
    }
}
