import AppKit

// Moving a live app to the build directory and removing it invalidates
// ServiceManagement's reference to its executable. Stop only this install.
let destination = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath()
let id = "io.github.silentiger-yyh.CodexWeekly"
let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter {
    !$0.isTerminated && $0.bundleURL?.resolvingSymlinksInPath().path == destination.path
}
if running.isEmpty {
    print("no")
} else {
    for app in running where !app.terminate() {
        fputs("Could not quit CodexWeekly. The existing app was left in place.\n", stderr)
        exit(1)
    }
    let deadline = Date(timeIntervalSinceNow: 5)
    while running.contains(where: { !$0.isTerminated }) {
        guard Date() < deadline else {
            fputs("CodexWeekly is still running. The existing app was left in place.\n", stderr)
            exit(1)
        }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
    }
    print("yes")
}
