import AppKit
import Darwin

@main
enum SecretScreenApplication {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.count == 3, arguments[1] == "--generate-app-icon" {
            do {
                try AppIconFactory.writeICNS(to: URL(fileURLWithPath: arguments[2]))
                return
            } catch {
                fputs("Failed to generate app icon: \(error)\n", stderr)
                exit(1)
            }
        }

        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        _ = application.setActivationPolicy(.accessory)
        application.run()
        withExtendedLifetime(delegate) {}
    }
}
