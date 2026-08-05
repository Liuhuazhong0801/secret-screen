# Secret Screen

[English](README.md)

Secret Screen 是一个使用 Swift 和 AppKit 开发的原生 macOS 视觉隐私遮罩。开启后，它会在选中的显示器上创建点击穿透的遮罩，并可在鼠标附近保留可配置的聚光区域，减少屏幕信息被旁人意外看到的风险。

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black)
![Swift 6.1](https://img.shields.io/badge/Swift-6.1-orange)
![License MIT](https://img.shields.io/badge/License-MIT-blue)
[![CI](https://github.com/Liuhuazhong0801/secret-screen/actions/workflows/ci.yml/badge.svg)](https://github.com/Liuhuazhong0801/secret-screen/actions/workflows/ci.yml)

> Secret Screen 是视觉辅助工具，不是物理防窥膜。它不能阻止截图、录屏、远程桌面捕获或外部摄像头拍摄。

## 功能

- 原生 AppKit 主界面，包含概览、快捷键、设置和关于页面
- 纯黑、深色半透明、毛玻璃三种遮罩样式
- 可关闭的鼠标聚光，以及小、中、大三档聚光区域
- 深色半透明支持 10%–90% 自定义遮罩透明度
- 支持多显示器及负坐标显示器布局，可单独选择需要防窥的屏幕
- 两组可自定义全局快捷键
- 菜单栏控制与可选开机自启动
- 跟随系统、浅色、深色三种主题
- 中文和英文界面
- “关于”页面支持 Sparkle 一键更新，可自动安装并重启应用
- 不申请录屏、辅助功能或输入监控权限
- 不截图、不做 OCR、不收集分析数据、不上传屏幕内容

每次启动时防窥遮罩都保持关闭。主界面只会在首次启动时自动打开；后续手动启动或开机自启动都只驻留菜单栏，直到用户选择“打开主界面”。

## 系统要求

- macOS 13 Ventura 或更高版本
- Universal 2 预构建版本同时支持 Intel 和 Apple Silicon Mac

## 安装

1. 从 [GitHub Releases](../../releases/latest) 下载最新 Universal DMG。
2. 打开 DMG。
3. 将 **Secret Screen** 拖入 **Applications**。
4. 从“应用程序”目录启动 Secret Screen。

## 首次安装安全提示

> [!WARNING]
> 当前社区构建仅使用本机临时签名，没有使用 Apple Developer ID，也没有经过 Apple 公证。macOS 因此无法验证开发者身份，也无法通过 Apple 公证服务确认下载的 App 是否包含已知恶意组件。如果 DMG 来自第三方转载地址，或者校验值与官方 Release 不一致，请不要绕过系统警告运行。

建议按以下方式安全安装：

1. 只从本仓库官方 [GitHub Releases](../../releases/latest) 页面同时下载 DMG 和对应的 `.sha256` 文件。
2. 将两个文件放在同一目录，在打开 DMG 前执行校验：

   ```bash
   shasum -a 256 -c Secret-Screen-v1.1.0-macOS-universal.dmg.sha256
   ```

3. 只有终端显示 `OK` 时才继续安装。
4. 打开 DMG，将 Secret Screen 拖入“应用程序”，然后尝试启动一次。
5. 如果 macOS 提示“无法验证开发者”或“Apple 无法检查是否包含恶意软件”，请进入“系统设置 → 隐私与安全性”，找到被阻止的 Secret Screen，然后点击“仍要打开”。
6. 根据提示使用 Mac 密码或 Touch ID 验证，再次检查警告内容；只有确认下载来源可信时才点击“打开”。

请勿全局关闭 Gatekeeper，也不要执行从不可信网站复制的命令来删除隔离属性。未来使用 Developer ID 签名并完成 Apple 公证后，将不再需要这个手动例外步骤。

## 默认快捷键

| 功能 | 快捷键 |
| --- | --- |
| 开启/关闭防窥 | `⌃⌥P` |
| 开启/关闭鼠标聚光 | `⌃⌥L` |

两组快捷键都可以在“快捷键”页面修改。若与 macOS 或其他应用冲突，应用会提示冲突，并保留上一次可用的组合键。

## 从源码构建

项目使用 SwiftPM 和 AppKit，并使用 Sparkle 2 提供自动更新能力。无需安装完整 Xcode，Swift 6.1 命令行工具即可构建。

发布脚本会分别为 `arm64` 和 `x86_64` 交叉编译，再将两个架构合并成一个 Universal 2 App。

根目录的 `VERSION` 是公开版本号的唯一来源，当前基线为 `1.0.0`。后续 Release 按语义化版本递增，同时每次发布都需要增加 `BUILD_NUMBER`。

```bash
make test
make app
make update-feed
```

构建产物：

- `dist/Secret Screen.app`
- 执行 `make dmg` 后生成 `dist/Secret-Screen-v1.1.0-macOS-universal.dmg`
- 执行 `make update-feed` 后生成 `dist/appcast.xml`

`make dmg` 会通过 Finder 保存“拖入应用程序”的窗口布局，因此需要在已登录的 macOS 图形界面会话中运行。

`make update-feed` 使用当前用户钥匙串中的 Sparkle EdDSA 密钥为 DMG 和 appcast 签名。GitHub Release 发布后会自动生成签名更新源，并部署到 `https://liuhuazhong0801.github.io/secret-screen/appcast.xml`。

完整发布顺序以及“中文在前、英文在后”的双语 Release 规范请参阅[发布指南](docs/RELEASING.md)。

## 隐私模型

Secret Screen 使用透明、点击穿透的 `NSPanel` 在本地绘制遮罩，不读取真实显示器的像素。键盘、鼠标、滚动和窗口操作仍会传递给遮罩下方的应用。

应用内效果预览是本地绘制的静态模拟画面，不会访问真实屏幕内容。

## 项目结构

```text
Sources/SecretScreen/        AppKit 应用和遮罩界面
Sources/SecretScreenCore/    设置、几何计算和展示状态
Sources/SecretScreenChecks/  无第三方依赖的回归检查
Assets/Brand/                App 图标源文件
scripts/                     App 和 DMG 打包脚本
```

## 参与贡献

欢迎提交贡献。创建 Pull Request 前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)，安全问题请参阅 [SECURITY.md](SECURITY.md)。

## 开源许可证

Secret Screen 使用 [MIT License](LICENSE)。
Sparkle 及其内置第三方组件的许可说明位于 [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES/)。
