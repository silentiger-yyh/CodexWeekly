import AppKit

extension MacChecks {
    static func checkMenuPanel(_ check: (Bool, String) -> Void) {
        let area = CGRect(x: -1920, y: 1117, width: 1920, height: 1050)
        let size = OrbSize(200).canvas
        for x in [area.minX, area.midX, area.maxX - size.width] {
            for y in [area.minY, area.maxY - size.height] {
                let ball = CGRect(origin: CGPoint(x: x, y: y), size: size)
                let menu = MenuPanel.placement(at: CGPoint(x: ball.midX, y: ball.midY), in: area, beside: ball)
                check(
                    area.contains(menu) && !menu.intersects(ball), "panel stays on the clicked screen, clear of the orb"
                )
                check(menu.size == MenuPanel.size, "orb scale does not resize the menu")
            }
        }
        let status = MenuPanel.placement(at: CGPoint(x: area.maxX - 40, y: area.maxY), in: area, beside: nil)
        check(area.contains(status) && area.maxY - status.maxY == 6, "anchor the panel under the menu bar")
        let small = CGRect(x: 0, y: -360, width: 540, height: 360)
        let fitted = MenuPanel.placement(at: .zero, in: small, beside: nil)
        check(small.contains(fitted) && fitted.height < MenuPanel.size.height, "fit short displays")

        let suite = "CodexWeekly.MenuPanel.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("card", forKey: "mode")
        defaults.set("solar", forKey: "orbTheme")
        defaults.set(175, forKey: "orbSizePercent")
        let widget = MacWidget(defaults: defaults)
        check(widget.menuStyle == .panel, "old preferences default to the panel")
        defaults.set("unknown", forKey: "menuStyle")
        check(widget.menuStyle == .panel, "recover unknown menu styles")
        widget.menuStyle = .system
        check(WidgetSettings(defaults: defaults).menuStyle == .system, "remember the system menu")
        let menu = widget.menu
        menu.delegate?.menuNeedsUpdate?(menu)
        let index = menu.indexOfItem(withTitle: "切换到面板菜单")
        check(index >= 0, "system menu includes a route back to the panel")
        menu.performActionForItem(at: index)
        let saved = WidgetSettings(defaults: defaults)
        check(saved.menuStyle == .panel, "remember panel selection")
        check(
            saved.mode == .card && saved.theme.rawValue == "solar" && saved.orbSize.percent == 175
                && saved.origin == nil, "the menu preference is independent of desktop settings")

        let controller = menu.delegate as! WidgetMenu
        let model = PanelMenuModel(controller: controller)
        model.openGallery()
        model.preview(OrbTheme(saved: "pulse"))
        check(
            model.previewTheme?.rawValue == "pulse" && widget.displayedTheme == saved.theme && widget.mode == .card,
            "use an inline preview in card mode")
        check(model.handleKey(53) && !model.inGallery && model.previewTheme == nil, "Escape leaves the gallery")
        model.preview(OrbTheme(saved: "aurora"))
        check(model.previewTheme == nil && widget.theme == saved.theme, "ignore stale preview callbacks")
    }
}
