import AppKit

enum WidgetCommand: Int {
    case visibility, refresh, motion, docking, pin, login, quit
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
        owner.finishOrbResize()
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
        let size = NSMenuItem()
        size.view = OrbSizeControl(owner: owner)
        menu.addItem(size)
        add("悬浮球动效", .motion, owner.animate)
        add("贴边自动隐藏", .docking, owner.autoHide)
        add("保持置顶", .pin, owner.pinned)
        let login = owner.loginItem.state
        add(login == .approval ? "开机自启（等待系统批准）" : "开机自启", .login, login == .enabled)
        menu.items.last?.toolTip = "登录 Mac 后自动启动 CodexWeekly"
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
        let login = owner.loginItem
        do {
            try login.toggle()
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法更改开机自启"
            if login.state == .updated {
                alert.informativeText = "应用已更新。请退出并重新打开 CodexWeekly 后再试。"
                alert.addButton(withTitle: "知道了")
                alert.runModal()
            } else {
                alert.informativeText = "请在「系统设置」的「登录项与扩展」中检查 CodexWeekly 的权限。"
                alert.addButton(withTitle: "打开系统设置")
                alert.addButton(withTitle: "取消")
                if alert.runModal() == .alertFirstButtonReturn { login.openSettings() }
            }
        }
    }
}
