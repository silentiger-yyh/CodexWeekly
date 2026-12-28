import Foundation
import ServiceManagement

struct LoginItem {
    enum State { case enabled, disabled, approval, updated }

    private let path: String
    private let launchedFile: NSNumber?

    init(path: String = Bundle.main.executablePath ?? "") {
        self.path = path
        launchedFile = Self.fileNumber(path)
    }

    private static func fileNumber(_ path: String) -> NSNumber? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: path)
        return attributes?[.systemFileNumber] as? NSNumber
    }

    static func state(for status: SMAppService.Status) -> State {
        switch status {
        case .enabled: return .enabled
        case .requiresApproval: return .approval
        // A fresh installation can report notFound before its first registration.
        case .notRegistered, .notFound: return .disabled
        @unknown default: return .approval
        }
    }

    var state: State {
        guard let launchedFile, launchedFile == Self.fileNumber(path) else { return .updated }
        return Self.state(for: SMAppService.mainApp.status)
    }

    func toggle() throws {
        let service = SMAppService.mainApp
        switch state {
        case .enabled: try service.unregister()
        case .disabled:
            try service.register()
            if service.status == .requiresApproval { openSettings() }
        case .approval: openSettings()
        case .updated: throw CocoaError(.executableNotLoadable)
        }
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
