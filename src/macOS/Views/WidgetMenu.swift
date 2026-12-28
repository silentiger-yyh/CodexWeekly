import AppKit
import ServiceManagement

enum WidgetCommand: Int {
    case visibility, refresh, card, ball = 4, motion, docking, pin, resetPosition, login, quit
}

@MainActor
final class WidgetMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private(set) var isOpen = false
    private unowned let owner: MacWidget

    init(owner: MacWidget) {
        self.owner = owner
        super.init()
        menu.delegate = self
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        isOpen = true
        owner.cancelHide()
    }
    func menuDidClose(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        isOpen = false
        owner.scheduleHide()
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === self.menu {
            rebuildMenu()
            return
        }
        for item in menu.items where item.image == nil {
            if let id = item.representedObject as? String, let option = OrbTheme(rawValue: id) {
                item.image = ThemePreview.icon(for: option)
            }
        }
    }
    private func rebuildMenu() {
        menu.removeAllItems()
        menu.autoenablesItems = false
        func add(_ title: String, _ command: WidgetCommand, _ checked: Bool = false, enabled: Bool = true) {
            let item = NSMenuItem(title: title, action: #selector(performCommand(_:)), keyEquivalent: "")
            item.tag = command.rawValue
            item.target = self
            item.state = checked ? .on : .off
            item.isEnabled = enabled
            menu.addItem(item)
        }
        add(owner.hidden || owner.tucked ? "显示到桌面" : "隐藏到菜单栏", .visibility)
        add("立即同步", .refresh, enabled: !owner.syncing)
        menu.addItem(.separator())
        add("卡片模式", .card, owner.mode == .card)
        add("悬浮球模式", .ball, owner.mode == .ball)
        menu.addItem(.separator())
        let themes = NSMenu(title: "悬浮球主题")
        themes.autoenablesItems = false
        themes.delegate = self
        for section in OrbTheme.sections {
            if !themes.items.isEmpty { themes.addItem(.separator()) }
            if #available(macOS 14.0, *) {
                themes.addItem(.sectionHeader(title: section.title))
            } else {
                themes.addItem(withTitle: section.title, action: nil, keyEquivalent: "").isEnabled = false
            }
            for option in section.themes {
                let item = NSMenuItem(title: option.title, action: #selector(selectTheme(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = option.rawValue
                item.state = option == owner.theme ? .on : .off
                themes.addItem(item)
            }
        }
        menu.addItem(withTitle: themes.title, action: nil, keyEquivalent: "").submenu = themes
        add("悬浮球动效", .motion, owner.animate)
        add("贴边自动隐藏", .docking, owner.autoHide)
        add("保持置顶", .pin, owner.pinned)
        add("移到屏幕右上角", .resetPosition)
        let login = SMAppService.mainApp.status
        add(login == .requiresApproval ? "登录时启动（等待系统批准）" : "登录时启动", .login, login == .enabled)
        menu.addItem(.separator())
        add("退出", .quit)
    }

    @objc private func selectTheme(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String, let selected = OrbTheme(rawValue: id) else { return }
        owner.selectTheme(selected)
    }

    @objc private func performCommand(_ sender: NSMenuItem) {
        if let command = WidgetCommand(rawValue: sender.tag) { owner.perform(command) }
    }

    func toggleLogin() {
        let login = SMAppService.mainApp
        do {
            if login.status == .enabled {
                try login.unregister()
            } else if login.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            } else {
                try login.register()
            }
        } catch { NSAlert(error: error).runModal() }
    }
}
