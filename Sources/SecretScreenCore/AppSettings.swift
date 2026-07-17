import Foundation

public enum AppTheme: String, CaseIterable, Sendable {
    case system
    case light
    case dark
}

public enum AppLanguage: String, CaseIterable, Sendable {
    case chinese
    case english

    public static func preferred(for preferredLanguages: [String]) -> AppLanguage {
        guard let primaryLanguage = preferredLanguages.first?.lowercased() else {
            return .english
        }
        return primaryLanguage == "zh" || primaryLanguage.hasPrefix("zh-") ? .chinese : .english
    }
}

public struct ShortcutModifiers: OptionSet, Equatable, Sendable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let command = ShortcutModifiers(rawValue: 1 << 0)
    public static let option = ShortcutModifiers(rawValue: 1 << 1)
    public static let control = ShortcutModifiers(rawValue: 1 << 2)
    public static let shift = ShortcutModifiers(rawValue: 1 << 3)

    public var displayText: String {
        var text = ""
        if contains(.control) { text += "⌃" }
        if contains(.option) { text += "⌥" }
        if contains(.shift) { text += "⇧" }
        if contains(.command) { text += "⌘" }
        return text
    }
}

public struct KeyboardShortcut: Equatable, Sendable {
    public let keyCode: UInt32
    public let modifiers: ShortcutModifiers
    public let keyLabel: String

    public init(keyCode: UInt32, modifiers: ShortcutModifiers, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    public var isValid: Bool {
        !modifiers.isEmpty && !keyLabel.isEmpty && keyCode <= UInt16.max
    }

    public var displayText: String {
        modifiers.displayText + keyLabel
    }

    public func conflicts(with other: KeyboardShortcut) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }

    public static let defaultOverlayToggle = KeyboardShortcut(
        keyCode: 35,
        modifiers: [.control, .option],
        keyLabel: "P"
    )

    public static let defaultSpotlightToggle = KeyboardShortcut(
        keyCode: 37,
        modifiers: [.control, .option],
        keyLabel: "L"
    )
}

public enum ShortcutAction: Equatable, Sendable {
    case overlayToggle
    case spotlightToggle

    public var defaultShortcut: KeyboardShortcut {
        switch self {
        case .overlayToggle:
            .defaultOverlayToggle
        case .spotlightToggle:
            .defaultSpotlightToggle
        }
    }
}

public enum ShortcutUpdateResult: Equatable, Sendable {
    case success
    case invalid
    case conflictsWithOtherAction
    case unavailable
}
