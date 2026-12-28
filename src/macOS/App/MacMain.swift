import AppKit

@main
struct MacMain {
    @MainActor
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--self-test") {
            MacChecks.run()
            return
        }
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--build-theme-icons" {
            do {
                try ThemePreview.writeIcons(to: URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true))
            } catch {
                fputs("Cannot build theme icons: \(error)\n", stderr)
                exit(1)
            }
            return
        }
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--preview-themes" {
            guard let png = ThemePreview.sheet() else { exit(1) }
            do { try png.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: .atomic) } catch {
                fputs("Cannot save theme preview: \(error)\n", stderr)
                exit(1)
            }
            return
        }
        // Launch Services normally delivers a reopen event. Direct executable
        // launches and additional app copies can start a second process instead.
        // Reserve the name atomically before creating a panel or quota monitor.
        let name = "io.github.silentiger-yyh.CodexWeekly.reopen.\(getuid())" as CFString
        let port = CFMessagePortCreateLocal(
            nil, name,
            { _, _, _, _ in
                MainActor.assumeIsolated { (NSApp.delegate as? MacWidget)?.reopen() }
                return nil
            }, nil, nil)
        if let port {
            CFMessagePortSetDispatchQueue(port, .main)
        } else if let existing = CFMessagePortCreateRemote(nil, name) {
            CFMessagePortSendRequest(existing, 0, nil, 0.25, 0, nil, nil)
            return
        }
        defer { if let port { CFMessagePortInvalidate(port) } }
        let delegate = MacWidget()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
