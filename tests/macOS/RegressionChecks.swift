import AppKit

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

    private static func checkSettings(_ check: (Bool, String) -> Void) {
        let suite = "CodexWeekly.Settings.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("compact", forKey: "mode")
        defaults.set("Pulse", forKey: "orbTheme")
        defaults.set("right", forKey: "edge")
        var settings = WidgetSettings(defaults: defaults)
        check(settings.mode == .card && defaults.string(forKey: "mode") == "card", "upgrade old mode")
        check(
            settings.theme.rawValue == "pulse" && settings.edge == .right && settings.pinned && settings.animate
                && settings.autoHide, "restore old appearance and defaults")
        let point = CGPoint(x: -1700, y: 1120)
        settings.animate = false
        settings.mode = .ball
        settings.pinned = false
        settings.save(origin: point, hidden: true)
        let saved = WidgetSettings(defaults: defaults)
        check(
            saved.mode == .ball && saved.theme == settings.theme && saved.edge == .right && saved.menuOnly
                && saved.origin == point && !saved.animate && !saved.pinned, "save full settings")
        defaults.set(false, forKey: "autoHide")
        check(WidgetSettings(defaults: defaults).edge == .free, "disabled auto-hide releases old dock")
    }
}
