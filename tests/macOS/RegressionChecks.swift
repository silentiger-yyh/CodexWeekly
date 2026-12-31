import AppKit
import ServiceManagement

extension MacChecks {
    static func checkContracts(_ check: (Bool, String) -> Void) {
        // Standalone --self-test is also supported outside a source checkout.
        if let directory = ProcessInfo.processInfo.environment["WEEKLY_FIXTURES"] {
            let url = URL(fileURLWithPath: directory).appendingPathComponent("quota.json")
            let data = try! Data(contentsOf: url)
            let fixture = try! JSONSerialization.jsonObject(with: data) as! WeeklyQuota.Object
            let now = Date(timeIntervalSince1970: fixture["now"] as! Double)
            let cases = fixture["cases"] as! [WeeklyQuota.Object]
            check(!cases.isEmpty, "shared quota cases")
            for item in cases {
                let result = WeeklyQuota.api(item["result"] as! WeeklyQuota.Object, at: now)
                check(
                    result?.left == WeeklyQuota.number(item["remaining"])
                        && result?.target(now) == WeeklyQuota.number(item["pace"]), item["name"] as! String)
            }
        }
        checkQuotaState(check)
        checkSettings(check)
        checkOrbSizing(check)
        checkDisplayPlacement(check)
        checkThemeHover(check)
        checkMenuPanel(check)
        checkPanelInput(check)
        checkLoginItem(check)
        checkStatusMenuPosition(check)
        checkAppIcon(check)
    }

    private static func checkThemeHover(_ check: (Bool, String) -> Void) {
        let suite = "CodexWeekly.Hover.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("solar", forKey: "orbTheme")
        defaults.set(200, forKey: "orbSizePercent")
        defaults.set(false, forKey: "motion")
        for mode in [Layout.ball, .card] {
            defaults.set(mode.rawValue, forKey: "mode")
            let widget = MacWidget(defaults: defaults)
            let saved = defaults.persistentDomain(forName: suite)! as NSDictionary
            let root = widget.menu
            root.delegate?.menuNeedsUpdate?(root)
            root.delegate?.menuWillOpen?(root)
            let menu = root.items.compactMap(\.submenu).first!
            let header = menu.items.first?.view as? MenuOrbPreview
            check((header != nil) == (mode == .card) && header?.orb == nil, "defer inline preview until submenu open")
            menu.delegate?.menuNeedsUpdate?(menu)
            menu.delegate?.menuWillOpen?(menu)
            func highlight(_ id: String?) {
                let item = id.flatMap { id in menu.items.first { $0.representedObject as? String == id } }
                menu.delegate?.menu?(menu, willHighlight: item)
            }
            func settle() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.14)) }
            highlight("neon")
            highlight("aurora")
            check(widget.displayedTheme == widget.theme, "don't build scenes while passing over rows")
            settle()
            let visible = header?.orb?.theme ?? widget.displayedTheme
            check(visible.rawValue == "aurora" && header?.orb?.running != true, "preview only the last highlight")
            check(
                widget.mode == mode && widget.orbSize.percent == 200 && widget.theme.rawValue == "solar"
                    && menu.items.filter { $0.state == .on }.map(\.title) == [widget.theme.title],
                "hover preserves mode, size and the saved checkmark")
            highlight(nil)
            check((header?.orb?.theme ?? widget.displayedTheme) == widget.theme, "restore when leaving the row")
            highlight("neon")
            menu.delegate?.menuDidClose?(menu)
            settle()
            check(header?.orb == nil && widget.displayedTheme == widget.theme, "close cancels pending hover")
            menu.delegate?.menuNeedsUpdate?(menu)
            menu.delegate?.menuWillOpen?(menu)
            highlight("pulse")
            settle()
            root.delegate?.menuDidClose?(root)
            check(header?.orb == nil && widget.displayedTheme == widget.theme, "closing parent releases active preview")
            check(saved.isEqual(defaults.persistentDomain(forName: suite)), "preview never writes preferences")
        }
    }

    private static func checkLoginItem(_ check: (Bool, String) -> Void) {
        check(LoginItem.state(for: .enabled) == .enabled, "login item is already enabled")
        check(LoginItem.state(for: .notRegistered) == .disabled, "login item is off")
        check(LoginItem.state(for: .notFound) == .disabled, "first login registration is available")
        check(LoginItem.state(for: .requiresApproval) == .approval, "respect system approval")
        let files = FileManager.default
        let path = files.temporaryDirectory.appendingPathComponent("WeeklyTest-\(UUID())")
        let previous = path.appendingPathExtension("previous")
        defer {
            try? files.removeItem(at: previous)
            try? files.removeItem(at: path)
        }
        try! Data().write(to: path)
        let login = LoginItem(path: path.path)
        try! files.moveItem(at: path, to: previous)
        try! Data().write(to: path)
        check(login.state == .updated, "detect replacement at the same path before contacting ServiceManagement")
    }

    private static func checkAppIcon(_ check: (Bool, String) -> Void) {
        let bundle = Bundle.main
        guard bundle.bundleURL.pathExtension == "app" else { return }
        guard let file = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
            let url = bundle.url(forResource: file, withExtension: nil),
            let icon = NSImage(contentsOf: url)
        else { fatalError("missing application icon") }
        let sizes = Set(icon.representations.filter { $0.pixelsWide == $0.pixelsHigh }.map(\.pixelsWide))
        check(
            sizes.isSuperset(of: [128, 256, 512, 1024]), "application icon covers Finder and Retina sizes")
    }

    private static func checkStatusMenuPosition(_ check: (Bool, String) -> Void) {
        let primary = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        let upper = CGRect(x: -91, y: 1117, width: 1920, height: 1080)
        let left = CGRect(x: -1920, y: -80, width: 1920, height: 1080)
        let button = CGRect(x: 1400, y: 1093, width: 60, height: 24)
        let otherButton = button.offsetBy(dx: 100, dy: 1080)
        let screens = [primary, upper, left]
        func anchor(_ x: CGFloat, _ y: CGFloat, from frame: CGRect) -> CGPoint {
            StatusItem.menuAnchor(at: CGPoint(x: x, y: y), buttonFrame: frame, screens: screens)
        }
        check(anchor(1407, 1100, from: button) == button.origin, "align with the local status button")
        check(anchor(1530, 2185, from: button) == otherButton.origin, "follow a click on the upper display")
        check(anchor(1430, 1105, from: otherButton) == button.origin, "follow a click back to the lower display")
        check(anchor(1430, 1117, from: otherButton) == button.origin, "top edge belongs to the menu bar below it")
        check(anchor(-170, 990, from: button) == CGPoint(x: -200, y: 976), "negative screen coordinates")
        check(anchor(-1919, 990, from: button).x == left.minX, "keep the anchor inside the clicked display")
    }

    // The build script supplies an isolated CLI returning a valid 41% reading.
    static func checkMonitor(_ check: (Bool, String) -> Void) {
        let monitor = QuotaMonitor()
        defer { monitor.suspend() }
        var changes = [QuotaMonitor.Change]()
        monitor.onChange = { changes.append($0) }
        func finishReading() {
            let deadline = Date().addingTimeInterval(5)
            while monitor.syncing && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
            check(!monitor.syncing && monitor.state.quota?.left == 41, "monitor receives the simulated reading")
        }
        monitor.sync()
        monitor.sync()
        check(monitor.syncing && changes == [.reading], "coalesce concurrent requests")
        finishReading()
        changes.removeAll()
        monitor.sync()
        check(changes == [.loading] && monitor.state.quota?.left == 41, "preserve quota during refresh")
        finishReading()
        monitor.suspend()
        changes.removeAll()
        monitor.sync()
        check(monitor.suspended && !monitor.syncing && changes.isEmpty, "suspend suppresses refresh")
        monitor.resume()
        check(!monitor.suspended && monitor.syncing && changes == [.reading, .loading], "wake refreshes once")
        finishReading()
    }

    private static func checkQuotaState(_ check: (Bool, String) -> Void) {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let reset = now.addingTimeInterval(3600)
        let online = WeeklyQuota(left: 41, reset: reset, observed: now)
        let cached = WeeklyQuota(left: 60, reset: reset, observed: now.addingTimeInterval(-60))
        var state = QuotaState()
        state.accept(.unavailable("offline"), cached: cached)
        check(state.quota?.left == 60 && state.isStale(at: now), "initial offline cache")
        state.accept(.current(online), cached: nil)
        check(
            !state.isStale(at: now.addingTimeInterval(119)) && state.isStale(at: now.addingTimeInterval(120)),
            "stale boundary")
        state.accept(.unavailable("offline"), cached: cached)
        check(state.quota?.left == 41 && state.isStale(at: now), "older cache cannot replace recent data")
        state.accept(.noWeek, cached: nil)
        state.accept(.unavailable("offline"), cached: online)
        check(!state.allowsCache && state.quota == nil, "no weekly quota blocks stale account data")
        state.accept(.current(online), cached: nil)
        check(state.allowsCache && state.error == nil && state.quota != nil, "recover after online reading")
        state.expire(at: reset)
        check(state.quota == nil, "clear old value at reset")
    }

    private static func checkOrbSizing(_ check: (Bool, String) -> Void) {
        check(OrbSize.standard.canvas == Layout.ball.size, "default size preserves the original artwork")
        check(OrbSize(0).canvas.width == 56 && OrbSize(999).canvas.width == 224, "clamp the size range")
        let area = CGRect(x: -1920, y: 1117, width: 1920, height: 1052)
        let center = CGPoint(x: -800, y: 1500)
        for percent in [50, 147, 200] {
            let size = OrbSize(percent)
            func box(_ edge: Edge) -> CGRect { size.frame(around: center, in: area, edge: edge) }
            let free = box(.free)
            check(free.midX == center.x && free.midY == center.y && free.width == free.height, "scale around center")
            check(
                box(.left).minX == area.minX && box(.right).maxX == area.maxX && box(.top).maxY == area.maxY
                    && box(.bottom).minY == area.minY, "retain dock on secondary screen")
            check(area.contains(size.frame(around: area.origin, in: area, edge: .free)), "stay on original screen")
        }
    }

    private static func checkPanelInput(_ check: (Bool, String) -> Void) {
        let suite = "CodexWeekly.Input.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "pin")
        defaults.set("ball", forKey: "mode")
        let widget = MacWidget(defaults: defaults)
        let panel = widget.panel
        panel.alphaValue = 0
        panel.ignoresMouseEvents = true
        defer { panel.orderOut(nil) }
        widget.previewOrbSize(OrbSize(150))
        widget.finishOrbResize()
        let original = panel.frame
        var clicks = [CGPoint]()
        panel.onContextMenu = { clicks.append($0) }
        let local = CGPoint(x: 40, y: 42)
        func click(_ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags = []) {
            let event = NSEvent.mouseEvent(
                with: type, location: local, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            panel.sendEvent(event)
        }
        click(.rightMouseDown)
        widget.perform(.pin)
        check(!widget.pinned && panel.level == .normal && !widget.hidden, "unpin preserves desktop mode")
        click(.rightMouseDown)
        _ = widget.applicationShouldHandleReopen(NSApp, hasVisibleWindows: true)
        click(.rightMouseDown)
        click(.leftMouseDown, .control)
        widget.perform(.pin)
        click(.rightMouseDown)
        check(widget.pinned && panel.level == .floating && panel.frame == original, "repin retains size and position")
        check(
            clicks == Array(repeating: panel.convertPoint(toScreen: local), count: 5),
            "secondary clicks survive level changes and reopen")
    }

    private static func checkSettings(_ check: (Bool, String) -> Void) {
        let suite = "CodexWeekly.Settings.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("compact", forKey: "mode")
        defaults.set("Pulse", forKey: "orbTheme")
        defaults.set("right", forKey: "edge")
        var settings = WidgetSettings(defaults: defaults)
        check(settings.orbSize == .standard, "old settings retain the original orb size")
        check(settings.mode == .card && defaults.string(forKey: "mode") == "card", "upgrade old mode")
        check(
            settings.theme.rawValue == "pulse" && settings.edge == .right && settings.pinned && settings.animate
                && settings.autoHide, "restore old appearance and defaults")
        let point = CGPoint(x: -1700, y: 1120)
        settings.animate = false
        settings.mode = .ball
        settings.pinned = false
        settings.orbSize = OrbSize(147)
        let screen = CGRect(x: -1920, y: 900, width: 1920, height: 1080)
        settings.savePlacement(
            CGRect(origin: point, size: settings.orbSize.canvas),
            on: WidgetDisplay(id: "upper", frame: screen, work: screen))
        settings.save(hidden: true)
        let saved = WidgetSettings(defaults: defaults)
        check(saved.orbSize.percent == 147, "restore the orb size")
        check(
            saved.mode == .ball && saved.theme == settings.theme && saved.edge == .right && saved.menuOnly
                && saved.origin == point && !saved.animate && !saved.pinned, "save full settings")
        defaults.set(false, forKey: "autoHide")
        check(WidgetSettings(defaults: defaults).edge == .free, "disabled auto-hide releases old dock")
    }
}
