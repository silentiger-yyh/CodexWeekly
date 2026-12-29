import AppKit

@MainActor
enum MacChecks {
    static func run() {
        var count = 0
        func check(_ condition: Bool, _ message: String) {
            if !condition { fatalError("Failed: " + message) }
            count += 1
        }
        checkContracts(check)
        MaterialChecks.run(check)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let reset = now.addingTimeInterval(84 * 3600)
        let week: [String: Any] = ["usedPercent": 59, "windowDurationMins": 10080, "resetsAt": reset.timeIntervalSince1970]
        let short: [String: Any] = ["usedPercent": 7, "windowDurationMins": 300, "resetsAt": reset.timeIntervalSince1970]
        let data: [String: Any] = ["rateLimitsByLimitId": ["codex": ["primary": short, "secondary": week]],
                                   "rateLimits": ["primary": short]]
        let q = WeeklyQuota.api(data, at: now)
        check(q?.left == 41 && q?.target(now) == 50, "week selection and pace")
        check(q?.target(reset) == 0 && q?.target(reset.addingTimeInterval(-700000)) == 100, "pace bounds")
        check(WeeklyQuota.api(["rateLimits": ["primary": week]], at: now)?.left == 41, "primary weekly")
        check(WeeklyQuota.api(data, at: reset) == nil, "expired quota")
        check(WeeklyQuota.parse(["primary": short], at: now) == nil, "ignore short quota")
        check(WeeklyQuota.parse(["limitId": "other", "secondary": week], at: now) == nil, "unrelated group")
        check(WeeklyQuota.number(true) == nil && WeeklyQuota.number(Double.nan) == nil, "reject invalid values")
        check(WeeklyQuota.percent(0) == "0%" && WeeklyQuota.percent(41.25) == "41.3%", "format")
        check(WeeklyQuota.interval == 30, "refresh interval")
        let sample: [String: Any] = ["type": "event_msg", "timestamp": ISO8601DateFormatter().string(from: now),
            "payload": ["type": "token_count", "rate_limits": ["secondary": ["window_minutes": 10080,
                "used_percent": 59, "resets_at": reset.timeIntervalSince1970]]]]
        let line = try! JSONSerialization.data(withJSONObject: sample)
        check(WeeklyQuota.event(line, now: now)?.left == 41, "event fallback")
        check(WeeklyQuota.event(line, now: reset) == nil, "event expiry")
        check(WeeklyQuota.event(Data("{}".utf8), now: now) == nil, "malformed event")
        if ProcessInfo.processInfo.environment["WEEKLY_MOCK_CLI"] == "1" {
            guard case .current(let result) = MacSource.fetch() else { fatalError("mock CLI handshake failed") }
            check(result.left == 41, "read-only CLI protocol")
            checkMonitor(check)
        }
        let area = CGRect(x: -1920, y: 28, width: 1920, height: 1052)
        for mode in Layout.allCases {
            let box = CGRect(origin: CGPoint(x: -520, y: 230), size: mode.size)
            check(Edge.dock(box, in: area, enabled: true).edge == .free, "drag away to undock")
            for edge in [Edge.left,.right,.top,.bottom] {
                let placed = edge.place(box, in: area)
                let handle = edge.handle(placed, in: area)
                check(Edge.nearest(placed, area) == edge, "snap")
                check(area.contains(handle) && min(handle.width,handle.height) == 10, "collapsed area")
                check(handle.integral == handle, "handle aligned to the window grid")
                check(area.contains(placed) && placed.size == mode.size, "restore")
                let dx = edge == .left ? -placed.width/2 : edge == .right ? placed.width/2 : 0
                let dy = edge == .bottom ? -placed.height/2 : edge == .top ? placed.height/2 : 0
                let overhang = placed.offsetBy(dx: dx, dy: dy)
                check(edge.slideOffset(for: placed.size) == CGPoint(x: dx*2, y: dy*2), "slide toward dock")
                check(Edge.dock(overhang, in: area, enabled: true) == (edge, placed), "overhang snaps")
                check(Edge.dock(placed, in: area, enabled: true, keeping: .free) == (edge, placed),
                      "recover flush positions marked free on relaunch")
                check(Edge.dock(overhang, in: area, enabled: false, keeping: edge) == (.free, placed),
                      "disabled auto-hide keeps window visible")
            }
        }
        let upper = CGRect(x: -100, y: 1100, width: 1920, height: 1080)
        let right = CGRect(x: upper.maxX-112, y: upper.midY, width: 112, height: 112)
        check(Edge.dock(right.offsetBy(dx: 56, dy: 0), in: upper, enabled: true) == (.right, right),
              "release at right edge of upper display")
        check(Edge.nearest(right.offsetBy(dx: -16, dy: 0), upper) == .right &&
              Edge.nearest(right.offsetBy(dx: -18, dy: 0), upper) == .free,
              "snap near edge without tucking the default position")
        let corner = right.offsetBy(dx: 0, dy: upper.maxY - right.maxY)
        check(Edge.dock(corner, in: upper, enabled: true, keeping: .top) == (.top, corner),
              "respect saved side at a corner")
        check(Layout.allCases.count == 2 && Layout.ball.next == .card && Layout.card.next == .ball, "layout cycle")
        check(Layout(saved: "compact") == .card && Layout(saved: "ball") == .ball, "layout migration")
        check(QuotaCard.countdown(84 * 3600) == "3天 12:00:00" &&
              QuotaCard.countdown(0.1) == "00:00:01" && QuotaCard.countdown(0) == "等待更新", "live countdown")
        let card = CardHost(rootView: QuotaPanel(quota: q, loading: false, error: nil, showsOrb: false,
                                                refresh: {}, switchOrb: { _ in }))
        let cardSize = card.fit()
        check(cardSize.width == 280 && (100...120).contains(cardSize.height), "original card size")
        func cardUpdate(_ warning: String?, loading: Bool = false) -> NSSize {
            card.update(QuotaPanel(quota: q, loading: loading, error: warning, showsOrb: true,
                                   refresh: {}, switchOrb: { _ in }))
        }
        check(cardUpdate(nil, loading: true) == cardSize && card.rootView.loading, "reuse measured card while syncing")
        check(cardUpdate("离线").height > cardSize.height, "room for cache warning")
        check(cardUpdate(nil) == cardSize, "restore card after clearing warning")
        check(MacOrb.point(25).x == 89.5 && MacOrb.point(50).y == 22.5 && WEEKLY_RING_WIDTH == 2.8, "ring geometry")
        // Check the same motion bands and pin positions as Windows BallTests.
        for size in [112, 224, 336] {
            let renderer = orbCreate(Int32(size))!
            defer { orbDestroy(renderer) }
            if size == 336 {
                // Measure the stroke at three o'clock without the white or gold markers.
                func green(_ amount: Double) -> [Int] {
                    orbQuota(renderer, amount, 50, 1)
                    let pixels = orbDraw(renderer, 0)!
                    let center = size / 2 * size + size / 2
                    return (90..<110).map { Int((pixels[center + $0] >> 8) & 255) }
                }
                let gain = zip(green(40), green(0)).map(-)
                let width = gain.filter { $0 > gain.max()! / 2 }.count
                check(abs(Double(width)/3 - WEEKLY_RING_WIDTH) < 0.35, "neon stroke at 3x")
            }
            let marker = Int(89.5*Double(size)/112)*size + size/2
            let tip = size*size/2 + Int(89.5*Double(size)/112)
            orbQuota(renderer, 25, 50, 1)
            let before = Array(UnsafeBufferPointer(start: orbDraw(renderer,0)!, count: size*size))
            check(before[0] == 0 && before[marker] == 0xffffca61 && before[tip] == 0xffffffff, "transparent margin, quota tip and time marker")
            orbPointer(renderer, 1, 0.78, -0.32)
            for _ in 0..<12 { _ = orbDraw(renderer, 0.04) }
            let moved = orbDraw(renderer, 0.02)!
            check(moved[marker] == before[marker] && moved[tip] == before[tip], "fixed dial during hover")
            func changed(_ inner: Double, _ outer: Double) -> Bool {
                var changed = 0, total = 0
                for i in before.indices {
                    let x = (Double(i%size)+0.5)*112/Double(size)-56
                    let y = (Double(i/size)+0.5)*112/Double(size)-56
                    let r = x*x+y*y
                    if r < inner*inner || r > outer*outer { continue }
                    total += 1
                    if before[i] != moved[i] { changed += 1 }
                }
                return changed > total/40
            }
            check(changed(15,29) && changed(36,40) && changed(42,51), "moving lens, trails and stars")
            orbPause(renderer)
            orbQuota(renderer, 0, 0, 0)
            check(orbDraw(renderer,0)![marker] != before[marker], "cleared marker")
        }
        let orb = MacOrb()
        orb.show(q, now: now, scale: 2)
        check(!orb.running && orb.root.bounds.width == 112, "static artwork")
        orb.setRunning(true)
        check(orb.running, "resume")
        orb.setRunning(false)
        orb.show(nil, now: reset, scale: 2)
        check(!orb.running, "pause")
        check(OrbTheme(saved: nil).rawValue == "neon" && OrbTheme(saved: "missing").rawValue == "neon", "old or unknown theme")
        check(OrbTheme(saved: "aurora").title == "极光星轨" && OrbTheme(saved: "solar").title == "日冕流金",
              "legacy theme preferences")
        check(Set(OrbTheme.allCases.map(\.rawValue)).count == OrbTheme.allCases.count, "unique theme IDs")
        check(Set(OrbTheme.allCases.map(\.title)).count == OrbTheme.allCases.count, "unique menu titles")
        let suite = "CodexWeekly.Checks.\(UUID())"
        let isolated = UserDefaults(suiteName: suite)!
        defer { isolated.removePersistentDomain(forName: suite) }
        isolated.set("pulse", forKey: "orbTheme")
        isolated.set("card", forKey: "mode")
        let widget = MacWidget(defaults: isolated)
        widget.menu.delegate?.menuNeedsUpdate?(widget.menu)
        let items = widget.menu.items
        let startup = items.first { $0.title.hasPrefix("开机自启") }
        check(startup?.toolTip == "登录 Mac 后自动启动 CodexWeekly" &&
              startup?.state == (widget.loginItem.state == .enabled ? .on : .off), "show the system login item state")
        guard let row = items.compactMap({ $0.view as? OrbSizeControl }).first,
              let slider = row.subviews.compactMap({ $0 as? NSSlider }).first,
              let resetButton = row.subviews.compactMap({ $0 as? NSButton }).first else { fatalError("missing size control") }
        check(slider.isContinuous && slider.minValue == 50 && slider.maxValue == 200 && slider.intValue == 100,
              "continuous size slider with default value")
        slider.doubleValue = 147
        slider.sendAction(slider.action, to: slider.target)
        check(widget.mode == .card && widget.orbSize.percent == 147 && resetButton.title == "147%" &&
              WidgetSettings(defaults: isolated).orbSize == widget.orbSize, "size control preserves card mode")
        resetButton.performClick(nil)
        check(widget.orbSize == .standard && slider.intValue == 100, "reset size using the percentage")
        check(items.allSatisfy { !["显示悬浮球", "悬浮球模式", "卡片模式"].contains($0.title) },
              "no duplicate mode switches in the context menu")
        check(items.first?.title == "隐藏到菜单栏" && items.contains { $0.title == "立即同步" } &&
              !zip(items, items.dropFirst()).contains { $0.isSeparatorItem && $1.isSeparatorItem },
              "keep visibility and refresh actions with a single separator between groups")
        guard let choices = widget.menu.items.compactMap(\.submenu).first else { fatalError("missing themes menu") }
        let options = choices.items.filter { $0.representedObject is String }
        check(options.count == OrbTheme.allCases.count && options.allSatisfy { $0.image == nil },
              "opening the root menu needs no artwork")
        check(options.map(\.title) == OrbTheme.allCases.map(\.title) &&
              options.compactMap { $0.representedObject as? String } == OrbTheme.allCases.map(\.rawValue),
              "menu title and ID order match the catalog")
        check(options.filter { $0.state == .on }.map(\.title) == [widget.theme.title] &&
              widget.theme.rawValue == "pulse", "saved theme selected on first open")
        choices.delegate?.menuNeedsUpdate?(choices)
        check(options.allSatisfy { $0.image?.size == NSSize(width: 24, height: 24) }, "load icons on submenu open")
        var previews = Set<Data>()
        for theme in OrbTheme.allCases {
            check(OrbTheme(saved: theme.rawValue) == theme, "theme preference round trip")
            check(OrbTheme(saved: theme.rawValue.uppercased()) == theme, "case-insensitive IDs")
            let icon = ThemePreview.icon(for: theme)
            if Bundle.main.bundleURL.pathExtension == "app" {
                let url = Bundle.main.url(forResource: theme.rawValue, withExtension: "png", subdirectory: "ThemeIcons")
                check(url.flatMap(NSImage.init(contentsOf:))?.representations.first?.pixelsWide == 112,
                      "packaged preview for " + theme.rawValue)
            }
            check(icon != nil && icon === ThemePreview.icon(for: theme), "reusable menu image")
            guard let preview = icon?.tiffRepresentation else { fatalError("Cannot render " + theme.rawValue) }
            check(previews.insert(preview).inserted, "distinct appearance for " + theme.rawValue)
            // Exercise the software renderer even on GPU-equipped build hosts.
            let ball = MacOrb(theme: theme, face: theme.make())
            for percent in [50, 147, 200] {
                let size = OrbSize(percent)
                ball.resize(to: size)
                ball.show(q, now: now, scale: 2)
                let text = ball.root.sublayers!.last as! CATextLayer
                check(ball.root.bounds.size == Layout.ball.size && ball.root.frame.size == size.canvas &&
                      text.rasterizationScale == size.factor * 2, "scaled artwork and readout for " + theme.rawValue)
                if theme.rawValue != "neon" {
                    let point = MacOrb.point(50)
                    ball.hover(CGPoint(x: point.x * size.factor, y: point.y * size.factor))
                    check(!ball.root.sublayers!.first!.sublayers![4].isHidden, "scaled marker hit testing")
                    ball.hover(nil)
                }
            }
            ball.resize(to: .standard)
            ball.show(q, now: now, scale: 2)
            check(ball.theme == theme && ball.root.bounds.size == Layout.ball.size, "theme geometry")
            guard theme.rawValue != "neon" else { continue }
            let scene = ball.root.sublayers!.first!
            let layers = scene.sublayers!
            let motion = layers[0], meter = layers[1], marker = layers[2], tip = layers[3]
            let hint = layers[4] as! CATextLayer
            func hasArtwork(_ layer: CALayer) -> Bool {
                if layer.contents != nil || layer.backgroundColor != nil || layer is CAShapeLayer { return true }
                guard let children = layer.sublayers, !children.isEmpty else { return false }
                return children.allSatisfy(hasArtwork)
            }
            check(scene.contents != nil && hasArtwork(motion), "layer artwork for " + theme.rawValue)
            check(motion.speed == 0 && marker.bounds.width == 5.5 && marker.position == MacOrb.point(50)
                && tip.position == MacOrb.point(41), "static dial and separate markers")
            ball.hover(marker.position)
            check(!hint.isHidden, "instant pace hint with motion off")
            ball.hover(nil)
            check(hint.isHidden, "pace hint dismiss")
            ball.setRunning(true)
            let image = meter.contents as AnyObject?
            let label = ball.root.sublayers!.last as! CATextLayer
            let text = label.string as AnyObject?
            let paceText = hint.string as AnyObject?
            ball.show(q, now: now.addingTimeInterval(30), scale: 2)
            check(text != nil && text === (label.string as AnyObject?) && paceText === (hint.string as AnyObject?),
                  "reuse unchanged quota and pace text")
            check(motion.speed == 1 && marker.position != MacOrb.point(50) &&
                  image != nil && image === (meter.contents as AnyObject?), "update pace without redrawing the arc")
            if theme.rawValue == "aurora" {
                let orbit = motion.sublayers!.first { $0.sublayers?.count == 2 }
                let turn = orbit?.animation(forKey: "turn") as? CABasicAnimation
                check(turn?.duration == 4 && (turn?.toValue as? Double ?? 0) < 0, "shared clockwise orbit")
            }
            ball.setRunning(false)
            check(motion.speed == 0 && !ball.running, "suspend motion")
            for reading in [100.0, 9.5, 0.0] {
                let value = WeeklyQuota(left: reading, reset: reset, observed: now)
                ball.show(value, now: now, scale: 2)
                check(tip.isHidden == (reading == 0) && !marker.isHidden && marker.position == MacOrb.point(50),
                      "independent quota and pace for " + theme.rawValue)
            }
            ball.hover(marker.position)
            ball.show(nil, now: reset, scale: 1)
            check(marker.isHidden && tip.isHidden && hint.isHidden && label.rasterizationScale == 1,
                  "clear hover and rescale text on a different display")
        }
        print("\(count) macOS checks passed")
    }
}
