import CoreGraphics
import Darwin
import Foundation
import SecretScreenCore

private struct CheckRunner {
    private(set) var passed = 0
    private(set) var failures: [String] = []

    mutating func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        if condition() {
            passed += 1
        } else {
            failures.append(name)
        }
    }
}

private func approximatelyEqual(_ lhs: Double, _ rhs: Double, tolerance: Double = 0.000_001) -> Bool {
    abs(lhs - rhs) <= tolerance
}

private func runGeometryChecks(_ runner: inout CheckRunner) {
    let centered = SpotlightGeometry.clampedRect(
        centeredAt: CGPoint(x: 500, y: 400),
        inside: CGRect(x: 0, y: 0, width: 1_000, height: 800),
        preferredSize: CGSize(width: 560, height: 340)
    )
    runner.check(centered == CGRect(x: 220, y: 230, width: 560, height: 340), "聚光区应以鼠标为中心")

    let bounds = CGRect(x: 0, y: 0, width: 1_000, height: 800)
    let size = CGSize(width: 360, height: 220)
    let lowerLeft = SpotlightGeometry.clampedRect(centeredAt: .zero, inside: bounds, preferredSize: size)
    runner.check(lowerLeft == CGRect(x: 0, y: 0, width: 360, height: 220), "聚光区应在左下边缘收拢")

    let upperRight = SpotlightGeometry.clampedRect(
        centeredAt: CGPoint(x: 1_000, y: 800),
        inside: bounds,
        preferredSize: size
    )
    runner.check(upperRight == CGRect(x: 640, y: 580, width: 360, height: 220), "聚光区应在右上边缘收拢")

    let negativeBounds = CGRect(x: -2_000, y: -1_000, width: 1_000, height: 800)
    let negative = SpotlightGeometry.clampedRect(
        centeredAt: CGPoint(x: -1_900, y: -900),
        inside: negativeBounds,
        preferredSize: size
    )
    runner.check(negative == CGRect(x: -2_000, y: -1_000, width: 360, height: 220), "应支持负坐标显示器")

    let smallBounds = CGRect(x: 0, y: 0, width: 320, height: 180)
    let fitted = SpotlightGeometry.clampedRect(
        centeredAt: CGPoint(x: 160, y: 90),
        inside: smallBounds,
        preferredSize: CGSize(width: 840, height: 520)
    )
    runner.check(fitted == smallBounds, "聚光区应缩小以适配小屏幕")

    let invalid = SpotlightGeometry.clampedRect(
        centeredAt: .zero,
        inside: CGRect(x: 0, y: 0, width: 0, height: 100),
        preferredSize: CGSize(width: 100, height: 100)
    )
    runner.check(invalid == .zero, "无效屏幕边界应返回空矩形")

    let leftScreen = CGRect(x: -1_920, y: 0, width: 1_920, height: 1_080)
    let globalPoint = CGPoint(x: -1_800, y: 900)
    runner.check(ScreenCoordinateMapper.contains(globalPoint, in: leftScreen), "应在负坐标中选中正确屏幕")
    runner.check(
        ScreenCoordinateMapper.localPoint(for: globalPoint, in: leftScreen) == CGPoint(x: 120, y: 900),
        "应把负全局坐标转换成屏幕局部坐标"
    )
    runner.check(
        !ScreenCoordinateMapper.contains(CGPoint(x: 0, y: 900), in: leftScreen),
        "共享边界点不应同时属于左侧屏幕"
    )
}

private func runPreferenceChecks(_ runner: inout CheckRunner) {
    runner.check(MaskStyle.solid.allowsSpotlightDisabled, "纯黑模式应允许关闭鼠标聚光")
    runner.check(MaskStyle.dimmed.allowsSpotlightDisabled, "深色半透明模式应允许关闭鼠标聚光")
    runner.check(MaskStyle.frosted.allowsSpotlightDisabled, "毛玻璃模式应允许关闭鼠标聚光")
    runner.check(
        approximatelyEqual(DimmedTransparency.defaultValue, 0.22),
        "默认遮罩透明度应为 22%"
    )
    runner.check(
        approximatelyEqual(Double(DimmedTransparency.maskOpacity(for: 0.22)), 0.78),
        "22% 遮罩透明度应对应 78% 黑色不透明度"
    )
    runner.check(
        approximatelyEqual(DimmedTransparency.clamped(-1), DimmedTransparency.minimum),
        "低于范围的透明度应收拢到 10%"
    )
    runner.check(
        approximatelyEqual(DimmedTransparency.clamped(2), DimmedTransparency.maximum),
        "高于范围的透明度应收拢到 90%"
    )
    runner.check(
        approximatelyEqual(DimmedTransparency.clamped(.nan), DimmedTransparency.defaultValue),
        "非有限透明度应回退到默认值"
    )
    runner.check(
        KeyboardShortcut.defaultOverlayToggle.displayText == "⌃⌥P",
        "快捷键应使用 macOS 修饰键符号显示"
    )
    runner.check(
        KeyboardShortcut.defaultOverlayToggle.conflicts(with: KeyboardShortcut(
            keyCode: 35,
            modifiers: [.control, .option],
            keyLabel: "x"
        )),
        "快捷键冲突应按键码和修饰键判断"
    )
    runner.check(
        !KeyboardShortcut(keyCode: 35, modifiers: [], keyLabel: "P").isValid,
        "无修饰键的快捷键应判定为无效"
    )

    let suiteName = "SecretScreenChecks.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suiteName) else {
        runner.check(false, "应能创建隔离的 UserDefaults")
        return
    }
    defer { defaults.removePersistentDomain(forName: suiteName) }
    defaults.removePersistentDomain(forName: suiteName)

    runner.check(
        AppLanguage.preferred(for: ["zh-Hans-CN", "en-US"]) == .chinese,
        "中文系统应默认使用中文"
    )
    runner.check(
        AppLanguage.preferred(for: ["en-US", "zh-Hans-CN"]) == .english,
        "英文系统应默认使用英文"
    )
    runner.check(
        AppLanguage.preferred(for: ["ja-JP"]) == .english,
        "非中文系统应默认使用英文"
    )
    runner.check(
        AppLanguage.preferred(for: []) == .english,
        "无法读取系统语言时应回退为英文"
    )

    let englishSuiteName = "SecretScreenChecks.English.\(UUID().uuidString)"
    if let englishDefaults = UserDefaults(suiteName: englishSuiteName) {
        englishDefaults.removePersistentDomain(forName: englishSuiteName)
        let englishInitial = PreferencesStore(
            defaults: englishDefaults,
            preferredLanguages: ["en-US"]
        )
        runner.check(englishInitial.appLanguage == .english, "英文系统首次启动应使用英文")
        englishDefaults.removePersistentDomain(forName: englishSuiteName)
    } else {
        runner.check(false, "应能创建英文环境的隔离 UserDefaults")
    }

    let initial = PreferencesStore(defaults: defaults, preferredLanguages: ["zh-Hans-CN"])
    runner.check(initial.maskStyle == .dimmed, "默认遮罩样式应为深色半透明")
    runner.check(initial.spotlightSize == .medium, "默认聚光区应为中等")
    runner.check(initial.spotlightEnabled, "默认应开启鼠标聚光")
    runner.check(initial.appTheme == .system, "默认主题应跟随系统")
    runner.check(initial.appLanguage == .chinese, "中文系统首次启动应使用中文")
    runner.check(!initial.hasCompletedFirstLaunch, "首次启动前不应标记为已完成")
    runner.check(initial.overlayShortcut == .defaultOverlayToggle, "默认防窥快捷键应为 ⌃⌥P")
    runner.check(initial.spotlightShortcut == .defaultSpotlightToggle, "默认聚光快捷键应为 ⌃⌥L")
    runner.check(initial.protectedDisplayIdentifiers == nil, "首次启动应默认保护所有屏幕")
    runner.check(
        approximatelyEqual(initial.dimmedTransparency, DimmedTransparency.defaultValue),
        "默认深色半透明透明度应为 22%"
    )

    initial.setMaskStyle(.dimmed)
    initial.setSpotlightSize(.large)
    initial.setSpotlightEnabled(false)
    initial.setDimmedTransparency(0.47)
    initial.setAppTheme(.dark)
    initial.setAppLanguage(.english)
    initial.setProtectedDisplayIdentifiers(["display-a", "display-b"])
    initial.markFirstLaunchCompleted()
    runner.check(initial.hasCompletedFirstLaunch, "显示首次启动主界面后应立即记录")
    let customOverlayShortcut = KeyboardShortcut(
        keyCode: 1,
        modifiers: [.command, .shift],
        keyLabel: "S"
    )
    initial.setShortcut(customOverlayShortcut, for: .overlayToggle)
    let reloaded = PreferencesStore(defaults: defaults, preferredLanguages: ["zh-Hans-CN"])
    runner.check(reloaded.maskStyle == .dimmed, "应立即保存遮罩样式")
    runner.check(reloaded.spotlightSize == .large, "应立即保存聚光区大小")
    runner.check(!reloaded.spotlightEnabled, "应立即保存鼠标聚光开关")
    runner.check(reloaded.appTheme == .dark, "应立即保存主题")
    runner.check(reloaded.appLanguage == .english, "应立即保存语言")
    runner.check(reloaded.hasCompletedFirstLaunch, "首次启动完成状态应持久化")
    let reloadedOnChineseSystem = PreferencesStore(
        defaults: defaults,
        preferredLanguages: ["zh-Hans-CN"]
    )
    runner.check(
        reloadedOnChineseSystem.appLanguage == .english,
        "手动选择的语言应优先于系统语言"
    )
    runner.check(reloaded.overlayShortcut == customOverlayShortcut, "应立即保存自定义快捷键")
    runner.check(
        reloaded.protectedDisplayIdentifiers == ["display-a", "display-b"],
        "应立即保存防窥屏幕选择"
    )
    reloaded.setProtectedDisplayIdentifiers([])
    runner.check(
        reloaded.protectedDisplayIdentifiers == ["display-a", "display-b"],
        "不应保存空的防窥屏幕选择"
    )
    runner.check(
        approximatelyEqual(reloaded.dimmedTransparency, 0.47),
        "应立即保存深色半透明透明度"
    )

    reloaded.setMaskStyle(.frosted)
    runner.check(!reloaded.spotlightEnabled, "切换到毛玻璃时应保留关闭的鼠标聚光")
    reloaded.setSpotlightEnabled(false)
    runner.check(!reloaded.spotlightEnabled, "毛玻璃模式应允许关闭鼠标聚光")

    reloaded.setMaskStyle(.dimmed)
    reloaded.setSpotlightEnabled(false)
    reloaded.setMaskStyle(.solid)
    runner.check(!reloaded.spotlightEnabled, "切换到纯黑时应保留关闭的鼠标聚光")
    reloaded.setSpotlightEnabled(false)
    runner.check(!reloaded.spotlightEnabled, "纯黑模式应允许关闭鼠标聚光")
    let solidReloaded = PreferencesStore(defaults: defaults)
    runner.check(!solidReloaded.spotlightEnabled, "纯黑关闭聚光状态应持久化")

    defaults.set("unknown-style", forKey: "maskStyle")
    defaults.set("enormous", forKey: "spotlightSize")
    defaults.set("not-a-boolean", forKey: "spotlightEnabled")
    defaults.set("not-a-number", forKey: "dimmedTransparency")
    defaults.set("unknown-theme", forKey: "appTheme")
    defaults.set("unknown-language", forKey: "appLanguage")
    defaults.set("", forKey: "overlayShortcutKeyLabel")
    let invalid = PreferencesStore(defaults: defaults, preferredLanguages: ["zh-Hans-CN"])
    runner.check(invalid.maskStyle == .dimmed, "未知遮罩样式应回退到深色半透明")
    runner.check(invalid.spotlightSize == .medium, "未知聚光区大小应回退到中等")
    runner.check(invalid.spotlightEnabled, "无效聚光开关应回退为开启")
    runner.check(invalid.appTheme == .system, "未知主题应回退为跟随系统")
    runner.check(invalid.appLanguage == .chinese, "未知语言应回退到系统首选语言")
    runner.check(invalid.overlayShortcut == .defaultOverlayToggle, "无效快捷键应回退为默认值")
    runner.check(
        approximatelyEqual(invalid.dimmedTransparency, DimmedTransparency.defaultValue),
        "无效透明度应回退到默认值"
    )
    runner.check(
        approximatelyEqual(
            defaults.persistentDomain(forName: suiteName)?["dimmedTransparency"] as? Double ?? -1,
            DimmedTransparency.defaultValue
        ),
        "无效透明度应写回默认值"
    )

    defaults.set(-1.0, forKey: "dimmedTransparency")
    let belowRange = PreferencesStore(defaults: defaults)
    runner.check(
        approximatelyEqual(belowRange.dimmedTransparency, DimmedTransparency.minimum),
        "持久化透明度低于范围时应收拢到 10%"
    )
    runner.check(
        approximatelyEqual(
            defaults.persistentDomain(forName: suiteName)?["dimmedTransparency"] as? Double ?? -1,
            DimmedTransparency.minimum
        ),
        "收拢后的最低透明度应写回设置"
    )

    belowRange.setDimmedTransparency(2)
    runner.check(
        approximatelyEqual(belowRange.dimmedTransparency, DimmedTransparency.maximum),
        "设置透明度高于范围时应收拢到 90%"
    )
    belowRange.setDimmedTransparency(.infinity)
    runner.check(
        approximatelyEqual(belowRange.dimmedTransparency, DimmedTransparency.defaultValue),
        "设置非有限透明度时应回退到默认值"
    )

    defaults.set(MaskStyle.solid.rawValue, forKey: "maskStyle")
    defaults.set(false, forKey: "spotlightEnabled")
    let migrated = PreferencesStore(defaults: defaults)
    runner.check(!migrated.spotlightEnabled, "旧版纯黑关闭聚光设置应继续保留")
    runner.check(
        defaults.persistentDomain(forName: suiteName)?["spotlightEnabled"] as? Bool == false,
        "旧版纯黑关闭聚光设置不应被改写"
    )

    defaults.set(MaskStyle.frosted.rawValue, forKey: "maskStyle")
    defaults.set(false, forKey: "spotlightEnabled")
    let frostedMigrated = PreferencesStore(defaults: defaults)
    runner.check(!frostedMigrated.spotlightEnabled, "旧版毛玻璃关闭聚光设置应继续保留")
    runner.check(
        defaults.persistentDomain(forName: suiteName)?["spotlightEnabled"] as? Bool == false,
        "旧版毛玻璃关闭聚光设置不应被改写"
    )

    defaults.set(MaskStyle.dimmed.rawValue, forKey: "maskStyle")
    defaults.set(false, forKey: "spotlightEnabled")
    let dimmedReloaded = PreferencesStore(defaults: defaults)
    runner.check(!dimmedReloaded.spotlightEnabled, "深色半透明关闭聚光设置不应被错误修正")
}

private func runPresentationChecks(_ runner: inout CheckRunner) {
    let solid = AppPresentationState(
        isOverlayEnabled: false,
        maskStyle: .solid,
        spotlightSize: .medium,
        isSpotlightEnabled: false,
        dimmedTransparency: 0.22,
        isOverlayShortcutAvailable: true,
        isSpotlightShortcutAvailable: false
    )
    runner.check(!solid.isOverlayEnabled, "展示状态应保留防窥开关")
    runner.check(!solid.isSpotlightEnabled, "纯黑展示状态应保留关闭的聚光")
    runner.check(solid.isSpotlightControlEnabled, "纯黑展示状态应启用聚光开关")
    runner.check(!solid.isDimmedTransparencyVisible, "纯黑展示状态应隐藏透明度")
    runner.check(!solid.isLaunchAtLoginEnabled, "展示状态默认应关闭开机自启动")
    runner.check(!solid.launchAtLoginRequiresApproval, "展示状态默认不应要求登录项审批")
    runner.check(solid.isOverlayShortcutAvailable, "展示状态应保留防窥快捷键注册结果")
    runner.check(!solid.isSpotlightShortcutAvailable, "展示状态应保留聚光快捷键注册结果")

    let dimmed = AppPresentationState(
        isOverlayEnabled: true,
        maskStyle: .dimmed,
        spotlightSize: .large,
        isSpotlightEnabled: false,
        dimmedTransparency: 2,
        appTheme: .dark,
        appLanguage: .english,
        overlayShortcut: KeyboardShortcut(keyCode: 1, modifiers: [.command, .shift], keyLabel: "S"),
        spotlightShortcut: .defaultSpotlightToggle,
        isLaunchAtLoginEnabled: true,
        isOverlayShortcutAvailable: true,
        isSpotlightShortcutAvailable: true,
        protectedDisplays: [
            ProtectedDisplayOption(
                identifier: "main-display",
                name: "Built-in Display",
                pixelWidth: 3_456,
                pixelHeight: 2_234,
                isMain: true,
                isSelected: true
            ),
            ProtectedDisplayOption(
                identifier: "external-display",
                name: "External Display",
                pixelWidth: 3_840,
                pixelHeight: 2_160,
                isMain: false,
                isSelected: false
            ),
        ]
    )
    runner.check(dimmed.isOverlayEnabled, "展示状态应支持防窥开启")
    runner.check(!dimmed.isSpotlightEnabled, "深色半透明展示状态应允许关闭聚光")
    runner.check(dimmed.isSpotlightControlEnabled, "深色半透明展示状态应启用聚光开关")
    runner.check(dimmed.isDimmedTransparencyVisible, "深色半透明展示状态应显示透明度")
    runner.check(dimmed.appTheme == .dark, "展示状态应保留主题")
    runner.check(dimmed.appLanguage == .english, "展示状态应保留语言")
    runner.check(dimmed.overlayShortcut.displayText == "⇧⌘S", "展示状态应保留自定义快捷键")
    runner.check(dimmed.isLaunchAtLoginEnabled, "展示状态应保留开机自启动状态")
    runner.check(dimmed.protectedDisplays.count == 2, "展示状态应列出所有已连接屏幕")
    runner.check(dimmed.protectedDisplays.first?.isSelected == true, "展示状态应保留屏幕选择")
    runner.check(dimmed.protectedDisplays.last?.isSelected == false, "展示状态应保留未选择屏幕")
    runner.check(
        approximatelyEqual(dimmed.dimmedTransparency, DimmedTransparency.maximum),
        "展示状态应收拢透明度"
    )

    let frosted = AppPresentationState(
        isOverlayEnabled: true,
        maskStyle: .frosted,
        spotlightSize: .small,
        isSpotlightEnabled: false,
        dimmedTransparency: 0.47,
        launchAtLoginRequiresApproval: true,
        isOverlayShortcutAvailable: false,
        isSpotlightShortcutAvailable: true
    )
    runner.check(!frosted.isSpotlightEnabled, "毛玻璃展示状态应保留关闭的聚光")
    runner.check(frosted.isSpotlightControlEnabled, "毛玻璃展示状态应启用聚光开关")
    runner.check(!frosted.isDimmedTransparencyVisible, "毛玻璃展示状态应隐藏透明度")
    runner.check(frosted.launchAtLoginRequiresApproval, "展示状态应保留登录项审批状态")
}

private func runVersionChecks(_ runner: inout CheckRunner) {
    runner.check(AppVersion("v0.2.0") == AppVersion("0.2"), "版本比较应忽略 v 前缀和末尾零")
    runner.check(AppVersion("0.10.0")! > AppVersion("0.9.9")!, "版本比较不应按字符串顺序判断")
    runner.check(AppVersion("1.0.1")! > AppVersion("1.0")!, "版本比较应支持不同组件数量")
    runner.check(AppVersion("2.0.0-beta.1") == AppVersion("2"), "稳定版检查应忽略标签后缀")
    runner.check(AppVersion("release-1.0") == nil, "无效版本标签应被拒绝")
    runner.check(AppVersion("") == nil, "空版本号应被拒绝")
}

private var runner = CheckRunner()
runGeometryChecks(&runner)
runPreferenceChecks(&runner)
runPresentationChecks(&runner)
runVersionChecks(&runner)

if runner.failures.isEmpty {
    print("SecretScreenChecks: \(runner.passed) checks passed")
} else {
    for failure in runner.failures {
        fputs("FAIL: \(failure)\n", stderr)
    }
    fputs("SecretScreenChecks: \(runner.failures.count) failed, \(runner.passed) passed\n", stderr)
    exit(1)
}
