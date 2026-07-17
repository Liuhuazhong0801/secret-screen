# Contributing

Thank you for helping improve Secret Screen.

## Before you start

- Search existing issues before opening a new one.
- Keep changes focused and avoid unrelated formatting rewrites.
- Do not add screen capture, analytics, telemetry, or third-party runtime dependencies without prior discussion.
- Preserve the permission-free privacy model unless a proposal explicitly explains why a new permission is necessary.

## Development setup

Requirements:

- macOS 13 or later
- Swift 6.1 command-line tools

Run the checks and strict build before submitting a pull request:

```bash
make test
./scripts/swiftpm.sh build -Xswiftc -warnings-as-errors
```

To build and launch the app locally:

```bash
make run
```

## Versioning

- Treat the root `VERSION` file as the only public-version source. The stable baseline is `1.0.0`.
- Increment the patch version for compatible fixes, the minor version for compatible features, and the major version for breaking changes.
- Increment `BUILD_NUMBER` for every distributed build.
- Update `CHANGELOG.md` and add matching release notes under `docs/releases/` before publishing a release.

## Pull requests

1. Fork the repository and create a focused branch.
2. Explain the user-visible behavior and implementation approach.
3. Include regression checks for core logic where practical.
4. Describe manual macOS validation for AppKit or overlay changes.
5. Confirm that protection remains off on every app launch.

By contributing, you agree that your contribution is licensed under the MIT License.
