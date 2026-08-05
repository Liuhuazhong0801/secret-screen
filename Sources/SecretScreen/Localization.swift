import SecretScreenCore

struct Localizer {
    let language: AppLanguage

    private func pick(_ chinese: String, _ english: String) -> String {
        language == .chinese ? chinese : english
    }

    var overview: String { pick("概览", "Overview") }
    var shortcuts: String { pick("快捷键", "Shortcuts") }
    var settings: String { pick("设置", "Settings") }
    var about: String { pick("关于", "About") }
    var privacyProtection: String { pick("防窥保护", "Privacy Protection") }
    var enabled: String { pick("已开启", "Enabled") }
    var disabled: String { pick("已关闭", "Disabled") }
    var toggleOverlayAccessibility: String { pick("开启或关闭防窥", "Enable or disable privacy protection") }
    var effectPreview: String { pick("效果预览", "Effect Preview") }
    var maskSettings: String { pick("遮罩设置", "Mask Settings") }
    var maskSettingsSubtitle: String {
        pick("设置会立即同步到状态栏，并在防窥开启时实时生效。", "Changes sync to the menu bar and take effect immediately.")
    }
    var maskStyle: String { pick("遮罩样式", "Mask Style") }
    var mouseSpotlight: String { pick("鼠标聚光", "Mouse Spotlight") }
    var spotlightSize: String { pick("聚光区大小", "Spotlight Size") }
    var maskTransparency: String { pick("遮罩透明度", "Mask Transparency") }
    var protectedDisplays: String { pick("防窥屏幕", "Protected Displays") }
    var protectedDisplaysSubtitle: String {
        pick(
            "选择需要启用防窥保护的屏幕，至少保留一台已连接屏幕。",
            "Choose which displays receive the privacy mask. Keep at least one connected display selected."
        )
    }
    var mainDisplay: String { pick("主显示器", "Main Display") }
    func protectDisplayAccessibility(_ name: String) -> String {
        pick("在 \(name) 上启用防窥", "Enable privacy protection on \(name)")
    }
    var spotlightWarning: String {
        pick("关闭鼠标聚光可能会影响鼠标操作，请谨慎操作", "Turning off the mouse spotlight may affect mouse operation. Proceed with caution.")
    }
    var shortcutsSubtitle: String {
        pick("点击快捷键区域后按下新的组合键，修改会同步到状态栏。", "Click a shortcut field, then press a new key combination. Changes sync to the menu bar.")
    }
    var overlayShortcutTitle: String { pick("开启 / 关闭防窥", "Toggle Privacy Protection") }
    var spotlightShortcutTitle: String { pick("切换鼠标聚光", "Toggle Mouse Spotlight") }
    var resetDefault: String { pick("恢复默认", "Reset") }
    var pressShortcut: String { pick("请按下快捷键…", "Press shortcut…") }
    var shortcutRegistered: String { pick("已注册，可正常使用", "Registered and ready") }
    var shortcutUnavailable: String { pick("注册失败，可继续使用界面控制", "Registration failed; interface controls remain available") }
    var shortcutInvalid: String { pick("快捷键必须包含至少一个修饰键", "Shortcut must include at least one modifier key") }
    var shortcutConflict: String { pick("快捷键与另一个功能冲突，请重新设置", "Shortcut conflicts with another action") }
    var shortcutSystemConflict: String { pick("快捷键已被系统或其他应用占用，已保留原设置", "Shortcut is used by macOS or another app; the previous shortcut was kept") }
    var shortcutEscapeHint: String { pick("按 Esc 取消录制", "Press Esc to cancel") }
    var settingsSubtitle: String { pick("管理启动方式、应用外观和界面语言。", "Manage startup behavior, appearance, and language.") }
    var launchAtLogin: String { pick("开机自启动", "Launch at Login") }
    var launchAtLoginDescription: String {
        pick(
            "登录 Mac 后自动启动 Secret Screen，仅在菜单栏运行，不会打开主界面。",
            "Automatically start Secret Screen after login. It stays in the menu bar without opening the main window."
        )
    }
    var launchAtLoginRequiresApproval: String {
        pick("需要在系统设置的“登录项”中允许 Secret Screen。", "Allow Secret Screen in System Settings > Login Items.")
    }
    var launchAtLoginUnavailable: String {
        pick("无法修改开机自启动，请确认 App 已正确签名。", "Unable to update the login item. Make sure the app is properly signed.")
    }
    var theme: String { pick("主题切换", "Theme") }
    var languageTitle: String { pick("语言设置", "Language") }
    var systemTheme: String { pick("跟随系统", "System") }
    var lightTheme: String { pick("浅色", "Light") }
    var darkTheme: String { pick("深色", "Dark") }
    var chinese: String { "中文" }
    var english: String { "English" }
    var version: String { pick("版本", "Version") }
    var softwareUpdate: String { pick("软件更新", "Software Update") }
    var checkForUpdates: String { pick("检查更新", "Check for Updates") }
    var checkingForUpdates: String { pick("检查中…", "Checking…") }
    var checking: String { pick("正在检查…", "Checking…") }
    var downloading: String { pick("正在下载…", "Downloading…") }
    var installAndRelaunch: String { pick("安装并重启", "Install and Relaunch") }
    var checkAgain: String { pick("再次检查", "Check Again") }
    var retry: String { pick("重试", "Retry") }
    func downloadingUpdate(_ version: String) -> String {
        pick("正在下载 \(version)…", "Downloading \(version)…")
    }
    func updateDownloaded(_ version: String) -> String {
        pick("\(version) 已下载", "\(version) is downloaded")
    }
    func upToDate(_ version: String) -> String {
        pick("当前已是最新版本（\(version)）", "You’re up to date (\(version))")
    }
    func updateAvailable(_ version: String) -> String {
        pick("发现新版本 \(version)", "Version \(version) is available")
    }
    var updateErrorUnknown: String { pick("检查更新失败，请稍后重试。", "The update check failed. Try again later.") }
    var aboutDescription: String {
        pick(
            "Secret Screen 是一个原生 macOS 视觉隐私遮罩工具。它不会读取或上传屏幕内容，也不申请屏幕录制、辅助功能或输入监控权限。",
            "Secret Screen is a native macOS visual privacy mask. It never reads or uploads screen content and requires no screen recording, accessibility, or input monitoring permissions."
        )
    }
    var privacyBoundary: String { pick("隐私边界", "Privacy Boundary") }
    var privacyBoundaryText: String {
        pick(
            "本应用提供视觉遮挡，不改变显示器物理可视角度，也不能保证阻止截图、录屏、远程桌面捕获或外部摄像头拍摄。",
            "This app provides visual masking only. It does not change the display's physical viewing angle or guarantee prevention of screenshots, recordings, remote desktop capture, or external camera photography."
        )
    }
    var openMainWindow: String { pick("打开主界面", "Open Main Window") }
    var enableProtection: String { pick("开启防窥", "Enable Protection") }
    var disableProtection: String { pick("关闭防窥", "Disable Protection") }
    var overlayShortcutStatus: String { pick("防窥快捷键", "Protection shortcut") }
    var spotlightShortcutStatus: String { pick("聚光快捷键", "Spotlight shortcut") }
    var unavailable: String { pick("不可用", "Unavailable") }
    var quit: String { pick("退出 Secret Screen", "Quit Secret Screen") }
    var appEnabledTooltip: String { pick("Secret Screen 已开启", "Secret Screen is enabled") }
    var appDisabledTooltip: String { pick("Secret Screen 已关闭", "Secret Screen is disabled") }
    var appAbout: String { pick("关于 Secret Screen", "About Secret Screen") }
    var hideApp: String { pick("隐藏 Secret Screen", "Hide Secret Screen") }
    var fileMenu: String { pick("文件", "File") }
    var closeWindow: String { pick("关闭窗口", "Close Window") }
    var windowMenu: String { pick("窗口", "Window") }
    var minimize: String { pick("最小化", "Minimize") }

    func maskStyleTitle(_ style: MaskStyle) -> String {
        switch style {
        case .solid: pick("纯黑", "Solid Black")
        case .dimmed: pick("深色半透明", "Dark Translucent")
        case .frosted: pick("毛玻璃", "Frosted Glass")
        }
    }

    func spotlightSizeTitle(_ size: SpotlightSize) -> String {
        switch size {
        case .small: pick("小", "Small")
        case .medium: pick("中", "Medium")
        case .large: pick("大", "Large")
        }
    }
}
