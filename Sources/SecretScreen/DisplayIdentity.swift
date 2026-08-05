import AppKit
import CoreGraphics

@MainActor
enum DisplayIdentity {
    static func identifier(for screen: NSScreen) -> String {
        let displayID = displayID(for: screen)
        if let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() {
            return CFUUIDCreateString(nil, uuid) as String
        }
        return "display-\(displayID)"
    }

    static func pixelDimensions(for screen: NSScreen) -> (width: Int, height: Int) {
        let displayID = displayID(for: screen)
        let width = CGDisplayPixelsWide(displayID)
        let height = CGDisplayPixelsHigh(displayID)
        if width > 0, height > 0 {
            return (width, height)
        }
        return (
            Int((screen.frame.width * screen.backingScaleFactor).rounded()),
            Int((screen.frame.height * screen.backingScaleFactor).rounded())
        )
    }

    private static func displayID(for screen: NSScreen) -> CGDirectDisplayID {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let value = screen.deviceDescription[key] as? NSNumber
        return CGDirectDisplayID(value?.uint32Value ?? 0)
    }
}
