import AppKit

@MainActor
enum MacChecks {
    static func run() {
        var count = 0
        func check(_ condition: Bool, _ message: String) {
            if !condition { fatalError("Failed: " + message) }
            count += 1
        }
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
        }
        let area = CGRect(x: -1920, y: 28, width: 1920, height: 1052)
        for mode in Layout.allCases {
            let box = CGRect(origin: CGPoint(x: -520, y: 230), size: mode.size)
            for edge in [Edge.left,.right,.top,.bottom] {
                let placed = edge.place(box, in: area)
                let handle = edge.handle(placed, in: area)
                check(Edge.nearest(placed, area) == edge, "snap")
                check(area.contains(handle) && min(handle.width,handle.height) == 10, "collapsed area")
                check(area.contains(placed) && placed.size == mode.size, "restore")
            }
        }
        check(Layout.ball.next.next.next == .ball, "layout cycle")
        check(MacOrb.point(25).x == 89.5 && MacOrb.point(50).y == 22.5 && MacOrb.stroke == 4.5, "ring geometry")
        // Check the same motion bands and pin positions as Windows BallTests.
        for size in [112, 224, 336] {
            let renderer = orbCreate(Int32(size))!
            defer { orbDestroy(renderer) }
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
        print("\(count) macOS checks passed")
    }
}
