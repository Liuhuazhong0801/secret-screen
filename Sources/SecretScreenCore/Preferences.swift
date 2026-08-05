import CoreGraphics
import Foundation

public enum MaskStyle: String, CaseIterable, Sendable {
    case solid
    case dimmed
    case frosted

    public var title: String {
        switch self {
        case .solid:
            "纯黑"
        case .dimmed:
            "深色半透明"
        case .frosted:
            "毛玻璃"
        }
    }

    public var allowsSpotlightDisabled: Bool {
        true
    }
}

public enum DimmedTransparency {
    public static let minimum = 0.10
    public static let maximum = 0.90
    public static let defaultValue = 0.22

    public static func clamped(_ value: Double) -> Double {
        guard value.isFinite else { return defaultValue }
        return min(max(value, minimum), maximum)
    }

    public static func maskOpacity(for transparency: Double) -> CGFloat {
        CGFloat(1 - clamped(transparency))
    }
}

public enum SpotlightSize: String, CaseIterable, Sendable {
    case small
    case medium
    case large

    public var title: String {
        switch self {
        case .small:
            "小"
        case .medium:
            "中"
        case .large:
            "大"
        }
    }

    public var dimensions: CGSize {
        switch self {
        case .small:
            CGSize(width: 360, height: 220)
        case .medium:
            CGSize(width: 560, height: 340)
        case .large:
            CGSize(width: 840, height: 520)
        }
    }
}

public final class PreferencesStore {
    private enum Key {
        static let maskStyle = "maskStyle"
        static let spotlightSize = "spotlightSize"
        static let spotlightEnabled = "spotlightEnabled"
        static let dimmedTransparency = "dimmedTransparency"
        static let appTheme = "appTheme"
        static let appLanguage = "appLanguage"
        static let hasCompletedFirstLaunch = "hasCompletedFirstLaunch"
        static let overlayShortcutKeyCode = "overlayShortcutKeyCode"
        static let overlayShortcutModifiers = "overlayShortcutModifiers"
        static let overlayShortcutKeyLabel = "overlayShortcutKeyLabel"
        static let spotlightShortcutKeyCode = "spotlightShortcutKeyCode"
        static let spotlightShortcutModifiers = "spotlightShortcutModifiers"
        static let spotlightShortcutKeyLabel = "spotlightShortcutKeyLabel"
        static let protectedDisplayIdentifiers = "protectedDisplayIdentifiers"
    }

    private let defaults: UserDefaults

    public private(set) var maskStyle: MaskStyle
    public private(set) var spotlightSize: SpotlightSize
    public private(set) var spotlightEnabled: Bool
    public private(set) var dimmedTransparency: Double
    public private(set) var appTheme: AppTheme
    public private(set) var appLanguage: AppLanguage
    public private(set) var hasCompletedFirstLaunch: Bool
    public private(set) var overlayShortcut: KeyboardShortcut
    public private(set) var spotlightShortcut: KeyboardShortcut
    public private(set) var protectedDisplayIdentifiers: Set<String>?

    public init(
        defaults: UserDefaults = .standard,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) {
        self.defaults = defaults

        let preferredLanguage = AppLanguage.preferred(for: preferredLanguages)
        let storedLanguage = defaults.object(forKey: Key.appLanguage) as? String

        defaults.register(defaults: [
            Key.maskStyle: MaskStyle.dimmed.rawValue,
            Key.spotlightSize: SpotlightSize.medium.rawValue,
            Key.spotlightEnabled: true,
            Key.dimmedTransparency: DimmedTransparency.defaultValue,
            Key.appTheme: AppTheme.system.rawValue,
            Key.hasCompletedFirstLaunch: false,
            Key.overlayShortcutKeyCode: KeyboardShortcut.defaultOverlayToggle.keyCode,
            Key.overlayShortcutModifiers: KeyboardShortcut.defaultOverlayToggle.modifiers.rawValue,
            Key.overlayShortcutKeyLabel: KeyboardShortcut.defaultOverlayToggle.keyLabel,
            Key.spotlightShortcutKeyCode: KeyboardShortcut.defaultSpotlightToggle.keyCode,
            Key.spotlightShortcutModifiers: KeyboardShortcut.defaultSpotlightToggle.modifiers.rawValue,
            Key.spotlightShortcutKeyLabel: KeyboardShortcut.defaultSpotlightToggle.keyLabel,
        ])

        maskStyle = MaskStyle(rawValue: defaults.string(forKey: Key.maskStyle) ?? "") ?? .dimmed
        spotlightSize = SpotlightSize(rawValue: defaults.string(forKey: Key.spotlightSize) ?? "") ?? .medium
        let storedSpotlightEnabled = defaults.object(forKey: Key.spotlightEnabled) as? Bool ?? true
        spotlightEnabled = storedSpotlightEnabled

        let storedDimmedTransparency = defaults.object(forKey: Key.dimmedTransparency) as? Double
        dimmedTransparency = DimmedTransparency.clamped(
            storedDimmedTransparency ?? DimmedTransparency.defaultValue
        )
        if storedDimmedTransparency == nil || dimmedTransparency != storedDimmedTransparency {
            defaults.set(dimmedTransparency, forKey: Key.dimmedTransparency)
        }

        appTheme = AppTheme(rawValue: defaults.string(forKey: Key.appTheme) ?? "") ?? .system
        appLanguage = AppLanguage(rawValue: storedLanguage ?? "") ?? preferredLanguage
        hasCompletedFirstLaunch = defaults.bool(forKey: Key.hasCompletedFirstLaunch)
        overlayShortcut = Self.loadShortcut(
            defaults: defaults,
            keyCodeKey: Key.overlayShortcutKeyCode,
            modifiersKey: Key.overlayShortcutModifiers,
            keyLabelKey: Key.overlayShortcutKeyLabel,
            fallback: .defaultOverlayToggle
        )
        spotlightShortcut = Self.loadShortcut(
            defaults: defaults,
            keyCodeKey: Key.spotlightShortcutKeyCode,
            modifiersKey: Key.spotlightShortcutModifiers,
            keyLabelKey: Key.spotlightShortcutKeyLabel,
            fallback: .defaultSpotlightToggle
        )
        if let storedIdentifiers = defaults.array(forKey: Key.protectedDisplayIdentifiers) as? [String] {
            let identifiers = Set(storedIdentifiers.filter { !$0.isEmpty })
            protectedDisplayIdentifiers = identifiers.isEmpty ? nil : identifiers
            if identifiers.isEmpty {
                defaults.removeObject(forKey: Key.protectedDisplayIdentifiers)
            }
        } else {
            protectedDisplayIdentifiers = nil
        }
    }

    public func setMaskStyle(_ style: MaskStyle) {
        maskStyle = style
        defaults.set(style.rawValue, forKey: Key.maskStyle)
    }

    public func setSpotlightSize(_ size: SpotlightSize) {
        spotlightSize = size
        defaults.set(size.rawValue, forKey: Key.spotlightSize)
    }

    public func setSpotlightEnabled(_ enabled: Bool) {
        spotlightEnabled = enabled
        defaults.set(enabled, forKey: Key.spotlightEnabled)
    }

    public func setDimmedTransparency(_ transparency: Double) {
        dimmedTransparency = DimmedTransparency.clamped(transparency)
        defaults.set(dimmedTransparency, forKey: Key.dimmedTransparency)
    }

    public func setAppTheme(_ theme: AppTheme) {
        appTheme = theme
        defaults.set(theme.rawValue, forKey: Key.appTheme)
    }

    public func setAppLanguage(_ language: AppLanguage) {
        appLanguage = language
        defaults.set(language.rawValue, forKey: Key.appLanguage)
    }

    public func setProtectedDisplayIdentifiers(_ identifiers: Set<String>) {
        let normalized = Set(identifiers.filter { !$0.isEmpty })
        guard !normalized.isEmpty else { return }
        protectedDisplayIdentifiers = normalized
        defaults.set(normalized.sorted(), forKey: Key.protectedDisplayIdentifiers)
    }

    public func markFirstLaunchCompleted() {
        guard !hasCompletedFirstLaunch else { return }
        hasCompletedFirstLaunch = true
        defaults.set(true, forKey: Key.hasCompletedFirstLaunch)
    }

    public func setShortcut(_ shortcut: KeyboardShortcut, for action: ShortcutAction) {
        guard shortcut.isValid else { return }
        switch action {
        case .overlayToggle:
            overlayShortcut = shortcut
            Self.saveShortcut(
                shortcut,
                defaults: defaults,
                keyCodeKey: Key.overlayShortcutKeyCode,
                modifiersKey: Key.overlayShortcutModifiers,
                keyLabelKey: Key.overlayShortcutKeyLabel
            )
        case .spotlightToggle:
            spotlightShortcut = shortcut
            Self.saveShortcut(
                shortcut,
                defaults: defaults,
                keyCodeKey: Key.spotlightShortcutKeyCode,
                modifiersKey: Key.spotlightShortcutModifiers,
                keyLabelKey: Key.spotlightShortcutKeyLabel
            )
        }
    }

    private static func loadShortcut(
        defaults: UserDefaults,
        keyCodeKey: String,
        modifiersKey: String,
        keyLabelKey: String,
        fallback: KeyboardShortcut
    ) -> KeyboardShortcut {
        let keyCode = (defaults.object(forKey: keyCodeKey) as? NSNumber)?.uint32Value ?? fallback.keyCode
        let modifiersRawValue = (defaults.object(forKey: modifiersKey) as? NSNumber)?.uint32Value
            ?? fallback.modifiers.rawValue
        let keyLabel = defaults.string(forKey: keyLabelKey) ?? fallback.keyLabel
        let shortcut = KeyboardShortcut(
            keyCode: keyCode,
            modifiers: ShortcutModifiers(rawValue: modifiersRawValue),
            keyLabel: keyLabel
        )
        guard shortcut.isValid else {
            saveShortcut(
                fallback,
                defaults: defaults,
                keyCodeKey: keyCodeKey,
                modifiersKey: modifiersKey,
                keyLabelKey: keyLabelKey
            )
            return fallback
        }
        return shortcut
    }

    private static func saveShortcut(
        _ shortcut: KeyboardShortcut,
        defaults: UserDefaults,
        keyCodeKey: String,
        modifiersKey: String,
        keyLabelKey: String
    ) {
        defaults.set(shortcut.keyCode, forKey: keyCodeKey)
        defaults.set(shortcut.modifiers.rawValue, forKey: modifiersKey)
        defaults.set(shortcut.keyLabel, forKey: keyLabelKey)
    }
}
