import CryptoKit
import Foundation
import SecretScreenCore

struct SoftwareUpdate: Sendable {
    let displayVersion: String
    let releasePageURL: URL
    let assetName: String
    let assetURL: URL
    let assetDigest: String
}

enum SoftwareUpdateError: Error, Sendable {
    case invalidCurrentVersion
    case invalidResponse
    case invalidRelease
    case noCompatibleAsset
    case missingDigest
    case checksumMismatch
    case downloadsDirectoryUnavailable
}

struct SoftwareUpdateService: Sendable {
    private static let latestReleaseURL = URL(
        string: "https://github.com/Liuhuazhong0801/secret-screen/releases/latest"
    )!

    func latestUpdate(currentVersion: String) async throws -> SoftwareUpdate? {
        guard let installedVersion = AppVersion(currentVersion) else {
            throw SoftwareUpdateError.invalidCurrentVersion
        }

        var request = URLRequest(
            url: Self.latestReleaseURL,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: 20
        )
        request.setValue("Secret-Screen/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (_, response) = try await URLSession.shared.data(for: request)
        try validate(response)
        guard
            let releasePageURL = response.url,
            releasePageURL.scheme == "https",
            releasePageURL.host == "github.com",
            Array(releasePageURL.pathComponents.suffix(3).dropLast()) == ["releases", "tag"],
            let releaseTag = releasePageURL.pathComponents.last,
            Self.isStableVersionTag(releaseTag),
            let availableVersion = AppVersion(releaseTag)
        else {
            throw SoftwareUpdateError.invalidRelease
        }
        guard availableVersion > installedVersion else { return nil }

        let assetName = "Secret-Screen-\(releaseTag)-macOS-\(Self.architectureLabel).dmg"
        guard
            let assetURL = URL(
                string: "https://github.com/Liuhuazhong0801/secret-screen/releases/download/\(releaseTag)/\(assetName)"
            ),
            let checksumURL = URL(string: assetURL.absoluteString + ".sha256")
        else {
            throw SoftwareUpdateError.invalidRelease
        }
        let digest = try await fetchChecksum(from: checksumURL, expectedFileName: assetName)

        return SoftwareUpdate(
            displayVersion: releaseTag,
            releasePageURL: releasePageURL,
            assetName: assetName,
            assetURL: assetURL,
            assetDigest: digest
        )
    }

    func downloadAndVerify(_ update: SoftwareUpdate) async throws -> URL {
        var request = URLRequest(url: update.assetURL)
        request.setValue("Secret-Screen-Updater/\(update.displayVersion)", forHTTPHeaderField: "User-Agent")
        let (temporaryURL, response) = try await URLSession.shared.download(for: request)
        try validate(response)

        let expectedDigest = String(update.assetDigest.dropFirst("sha256:".count)).lowercased()
        let actualDigest = try Self.sha256(of: temporaryURL)
        guard actualDigest == expectedDigest else {
            throw SoftwareUpdateError.checksumMismatch
        }

        let fileName = update.assetName
        guard
            fileName == URL(fileURLWithPath: fileName).lastPathComponent,
            fileName.lowercased().hasSuffix(".dmg")
        else {
            throw SoftwareUpdateError.invalidRelease
        }

        let fileManager = FileManager.default
        guard let downloadsDirectory = fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            throw SoftwareUpdateError.downloadsDirectoryUnavailable
        }
        try fileManager.createDirectory(at: downloadsDirectory, withIntermediateDirectories: true)
        let destinationURL = Self.availableDestination(
            in: downloadsDirectory,
            fileName: fileName,
            fileManager: fileManager
        )
        try fileManager.moveItem(at: temporaryURL, to: destinationURL)
        return destinationURL
    }

    private func validate(_ response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
            throw SoftwareUpdateError.invalidResponse
        }
    }

    private func fetchChecksum(from url: URL, expectedFileName: String) async throws -> String {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("Secret-Screen-Updater", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response)

        let fields = String(decoding: data, as: UTF8.self).split(whereSeparator: { $0.isWhitespace })
        guard fields.count >= 2 else { throw SoftwareUpdateError.missingDigest }
        let digest = String(fields[0]).lowercased()
        let fileName = String(fields[1]).trimmingPrefix("*")
        guard fileName == expectedFileName, Self.validSHA256Digest("sha256:\(digest)") else {
            throw SoftwareUpdateError.missingDigest
        }
        return "sha256:\(digest)"
    }

    private static var architectureLabel: String {
#if arch(arm64)
        "arm64"
#elseif arch(x86_64)
        "x86_64"
#else
        "unsupported"
#endif
    }

    private static func isStableVersionTag(_ tag: String) -> Bool {
        guard tag.first == "v" || tag.first == "V" else { return false }
        let parts = tag.dropFirst().split(separator: ".", omittingEmptySubsequences: false)
        return !parts.isEmpty && parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy { character in
                guard let value = character.asciiValue else { return false }
                return (48...57).contains(value)
            }
        }
    }

    private static func validSHA256Digest(_ digest: String) -> Bool {
        guard digest.hasPrefix("sha256:") else { return false }
        let value = digest.dropFirst("sha256:".count)
        return value.count == 64 && value.allSatisfy { $0.isHexDigit }
    }

    private static func sha256(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func availableDestination(
        in directory: URL,
        fileName: String,
        fileManager: FileManager
    ) -> URL {
        let initial = directory.appendingPathComponent(fileName)
        guard fileManager.fileExists(atPath: initial.path) else { return initial }

        let fileURL = URL(fileURLWithPath: fileName)
        let fileExtension = fileURL.pathExtension
        let stem = fileURL.deletingPathExtension().lastPathComponent
        for index in 2...999 {
            let candidate = directory.appendingPathComponent("\(stem)-\(index).\(fileExtension)")
            if !fileManager.fileExists(atPath: candidate.path) { return candidate }
        }
        return directory.appendingPathComponent("\(stem)-\(UUID().uuidString).\(fileExtension)")
    }
}
