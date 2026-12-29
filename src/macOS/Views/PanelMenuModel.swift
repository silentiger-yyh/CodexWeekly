import AppKit
import Combine

// Only navigation and highlight state belong to the panel. Commands and
// persistent settings go through the same coordinator as the system menu.
@MainActor
final class PanelMenuModel: ObservableObject {
    unowned let controller: WidgetMenu
    var owner: MacWidget { controller.owner }
    @Published private(set) var inGallery = false
    @Published private(set) var previewTheme: OrbTheme?
    @Published private(set) var login: LoginItem.State
    private(set) var desktopPreview = false
    private var target: OrbTheme?

    init(controller: WidgetMenu) {
        self.controller = controller
        login = controller.owner.loginItem.state
    }

    func perform(_ command: WidgetCommand) {
        switch command {
        case .visibility, .quit:
            controller.dismissPanel()
        case .motion, .pin, .docking, .login, .refresh:
            objectWillChange.send()
        }
        owner.perform(command)
        if command == .login { login = owner.loginItem.state }
    }

    func openGallery() {
        owner.finishOrbResize()
        if let panel = controller.panel {
            desktopPreview = owner.showsOrb && !panel.frame.intersects(owner.panel.frame)
        }
        inGallery = true
    }

    func back() {
        target = nil
        controller.cancelHover()
        preview(nil)
        inGallery = false
    }

    func hover(_ theme: OrbTheme, entered: Bool) {
        guard inGallery, entered || target == theme else { return }
        target = entered ? theme : nil
        // Crossing the gap between two tiles shouldn't flash the saved face.
        controller.hover(target, delayRestore: true)
    }

    func preview(_ theme: OrbTheme?) {
        guard inGallery else { return }
        previewTheme = theme
        if desktopPreview { owner.previewTheme(theme) }
    }

    func select(_ theme: OrbTheme) {
        // Commit first so the displayed scene is reused on selection.
        owner.selectTheme(theme)
        controller.dismissPanel()
    }

    func handleKey(_ key: UInt16) -> Bool {
        if key == 53 {  // Escape
            if inGallery { back() } else { controller.dismissPanel() }
            return true
        }
        guard inGallery else { return false }
        if key == 51 {
            back()
            return true
        }
        let themes = OrbTheme.allCases
        guard let current = themes.firstIndex(of: target ?? owner.theme) else { return false }
        let step: Int
        switch key {
        case 123: step = -1
        case 124: step = 1
        case 125: step = ThemeGallery.columns
        case 126: step = -ThemeGallery.columns
        case 36, 76, 49:
            select(themes[current])
            return true
        default: return false
        }
        let next = (current + step + themes.count) % themes.count
        hover(themes[next], entered: true)
        return true
    }
}
