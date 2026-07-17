# Release Guide / 发布指南

GitHub Release 不提供按访问者语言自动切换正文的功能。Secret Screen 的 Release 说明固定使用同一份中英双语正文，并始终将中文放在英文前面，使页面默认首先展示中文。

Use one bilingual GitHub Release body. Chinese must appear first, followed by English, because GitHub Releases do not provide automatic body localization.

## 发布顺序

1. 更新 `VERSION`、`BUILD_NUMBER` 和 `CHANGELOG.md`。
2. 运行 `make test` 和严格 Swift 构建。
3. 运行 `make update-feed`，生成 Universal DMG、SHA-256 文件和签名 appcast。
4. 验证 App 和 DMG 内的主程序均包含 `arm64` 与 `x86_64`。
5. 使用 `.github/RELEASE_TEMPLATE.md` 编写发布说明，保留“中文在前、English 在后”的顺序。
6. 先创建 GitHub Release，并上传 DMG 与 `.sha256` 文件。
7. 确认 Release 下载链接返回成功后，再把 `dist/appcast.xml` 部署到 `https://www.secret-screen.cn/appcast.xml`。
8. 最后验证线上 appcast 与本地签名文件完全一致。

## Release order

1. Update `VERSION`, `BUILD_NUMBER`, and `CHANGELOG.md`.
2. Run the regression checks and strict Swift build.
3. Run `make update-feed` to produce the Universal DMG, SHA-256 file, and signed appcast.
4. Verify that the executable in both the App and DMG contains `arm64` and `x86_64`.
5. Write release notes from `.github/RELEASE_TEMPLATE.md`, keeping Chinese before English.
6. Publish the GitHub Release and upload the DMG and `.sha256` file first.
7. Only after the Release asset is downloadable, deploy `dist/appcast.xml` to `https://www.secret-screen.cn/appcast.xml`.
8. Verify that the deployed appcast is byte-for-byte identical to the signed local file.
