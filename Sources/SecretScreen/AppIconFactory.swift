import AppKit

@MainActor
enum AppIconFactory {
    static func makeImage(size: CGFloat) -> NSImage {
        let image = NSImage(
            size: NSSize(width: size, height: size),
            flipped: false
        ) { rect in
            draw(in: rect)
            return true
        }
        image.isTemplate = false
        return image
    }

    static func writeMasterPNG(to url: URL) throws {
        let data = try pngData(pixelSize: 1_024)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    static func writeICNS(to url: URL) throws {
        let representations: [(type: String, size: Int)] = [
            ("icp4", 16),
            ("icp5", 32),
            ("icp6", 64),
            ("ic07", 128),
            ("ic08", 256),
            ("ic09", 512),
            ("ic10", 1_024),
        ]
        var chunks = Data()
        for representation in representations {
            let png = try pngData(pixelSize: representation.size)
            guard let typeData = representation.type.data(using: .ascii), typeData.count == 4 else {
                throw AppIconError.invalidIconType
            }
            chunks.append(typeData)
            chunks.appendBigEndianUInt32(UInt32(png.count + 8))
            chunks.append(png)
        }

        var container = Data("icns".utf8)
        container.appendBigEndianUInt32(UInt32(chunks.count + 8))
        container.append(chunks)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try container.write(to: url, options: .atomic)
    }

    private static func pngData(pixelSize: Int) throws -> Data {
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSize,
            pixelsHigh: pixelSize,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bitmapFormat: [],
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw AppIconError.unableToCreateBitmap
        }

        bitmap.size = NSSize(width: pixelSize, height: pixelSize)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
        NSGraphicsContext.restoreGraphicsState()

        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw AppIconError.unableToEncodePNG
        }
        return data
    }

    private static func draw(in rect: NSRect) {
        if let sourceIcon {
            NSGraphicsContext.current?.imageInterpolation = .high
            sourceIcon.draw(
                in: rect,
                from: NSRect(origin: .zero, size: sourceIcon.size),
                operation: .sourceOver,
                fraction: 1,
                respectFlipped: true,
                hints: [.interpolation: NSImageInterpolation.high]
            )
            return
        }

        drawFallback(in: rect)
    }

    private static let sourceIcon: NSImage? = {
        if let bundledURL = Bundle.main.url(forResource: "AppIcon", withExtension: "png"),
           let image = NSImage(contentsOf: bundledURL) {
            return image
        }

        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = repositoryRoot
            .appendingPathComponent("Assets", isDirectory: true)
            .appendingPathComponent("Brand", isDirectory: true)
            .appendingPathComponent("app-icon-1024.png")
        return NSImage(contentsOf: sourceURL)
    }()

    private static func drawFallback(in rect: NSRect) {
        let scale = rect.width / 1_024
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        }

        NSColor.clear.setFill()
        rect.fill()

        let tileRect = rect.insetBy(dx: 52 * scale, dy: 52 * scale)
        let tilePath = NSBezierPath(
            roundedRect: tileRect,
            xRadius: 224 * scale,
            yRadius: 224 * scale
        )
        let gradient = NSGradient(colors: [
            NSColor(red: 0.22, green: 0.56, blue: 1.00, alpha: 1),
            NSColor(red: 0.08, green: 0.30, blue: 0.83, alpha: 1),
        ])
        gradient?.draw(in: tilePath, angle: -55)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
        shadow.shadowBlurRadius = 34 * scale
        shadow.shadowOffset = NSSize(width: 0, height: -16 * scale)
        shadow.set()

        let shield = NSBezierPath()
        shield.move(to: point(512, 820))
        shield.curve(to: point(292, 680), controlPoint1: point(440, 792), controlPoint2: point(352, 738))
        shield.curve(to: point(352, 376), controlPoint1: point(286, 556), controlPoint2: point(302, 438))
        shield.curve(to: point(512, 214), controlPoint1: point(404, 304), controlPoint2: point(462, 250))
        shield.curve(to: point(672, 376), controlPoint1: point(562, 250), controlPoint2: point(620, 304))
        shield.curve(to: point(732, 680), controlPoint1: point(722, 438), controlPoint2: point(738, 556))
        shield.curve(to: point(512, 820), controlPoint1: point(672, 738), controlPoint2: point(584, 792))
        shield.close()
        NSColor.white.withAlphaComponent(0.96).setFill()
        shield.fill()
        NSGraphicsContext.restoreGraphicsState()

        let eye = NSBezierPath()
        eye.move(to: point(344, 516))
        eye.curve(to: point(512, 620), controlPoint1: point(398, 588), controlPoint2: point(450, 620))
        eye.curve(to: point(680, 516), controlPoint1: point(574, 620), controlPoint2: point(626, 588))
        eye.curve(to: point(512, 412), controlPoint1: point(626, 444), controlPoint2: point(574, 412))
        eye.curve(to: point(344, 516), controlPoint1: point(450, 412), controlPoint2: point(398, 444))
        eye.lineWidth = 38 * scale
        eye.lineJoinStyle = .round
        NSColor(red: 0.10, green: 0.36, blue: 0.88, alpha: 1).setStroke()
        eye.stroke()

        let pupil = NSBezierPath(ovalIn: NSRect(
            x: point(512, 516).x - 62 * scale,
            y: point(512, 516).y - 62 * scale,
            width: 124 * scale,
            height: 124 * scale
        ))
        NSColor(red: 0.10, green: 0.36, blue: 0.88, alpha: 1).setFill()
        pupil.fill()

        let highlight = NSBezierPath(ovalIn: NSRect(
            x: point(486, 550).x - 15 * scale,
            y: point(486, 550).y - 15 * scale,
            width: 30 * scale,
            height: 30 * scale
        ))
        NSColor.white.withAlphaComponent(0.90).setFill()
        highlight.fill()
    }
}

private enum AppIconError: Error {
    case unableToCreateBitmap
    case unableToEncodePNG
    case invalidIconType
}

private extension Data {
    mutating func appendBigEndianUInt32(_ value: UInt32) {
        var bigEndianValue = value.bigEndian
        Swift.withUnsafeBytes(of: &bigEndianValue) { bytes in
            append(contentsOf: bytes)
        }
    }
}
