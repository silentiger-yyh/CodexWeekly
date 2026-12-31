import AppKit

extension MacChecks {
    static func checkDisplayPlacement(_ check: (Bool, String) -> Void) {
        let suite = "CodexWeekly.Displays.\(UUID())"
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let builtIn = WidgetDisplay(
            id: "internal", frame: CGRect(x: 0, y: 0, width: 1600, height: 1000),
            work: CGRect(x: 0, y: 0, width: 1520, height: 970))
        let bounds = CGRect(x: -80, y: 1000, width: 1920, height: 1080)
        let upper = WidgetDisplay(id: "external", frame: bounds, work: bounds)
        let side = bounds.offsetBy(dx: -1840, dy: -1240)
        let left = WidgetDisplay(id: upper.id, frame: side, work: side)
        let other = WidgetDisplay(id: "other", frame: upper.frame, work: upper.work)
        let original = CGRect(x: 1440, y: 1750, width: 224, height: 224)
        var screens = [builtIn, upper]
        func reset(_ frame: CGRect = original, edge: Edge = .free) {
            preferences.removePersistentDomain(forName: suite)
            preferences.set(NSStringFromPoint(frame.origin), forKey: "origin")
            preferences.set(edge.rawValue, forKey: "edge")
            preferences.set(false, forKey: "motion")
            preferences.set(200, forKey: "orbSizePercent")
            preferences.set("ball", forKey: "mode")
        }
        func saved() -> WidgetSettings { WidgetSettings(defaults: preferences) }
        func makeWidget() -> MacWidget {
            let widget = MacWidget(defaults: preferences, displays: { screens })
            widget.panel.alphaValue = 0
            widget.panel.ignoresMouseEvents = true
            widget.restoreWindowPosition()
            return widget
        }
        func settle() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4)) }
        let changed = Notification(name: NSApplication.didChangeScreenParametersNotification)
        reset()
        let widget = makeWidget()
        check(widget.panel.frame == original && saved().placement?.id == upper.id, "migrate upper display position")
        let preference = saved().placement
        screens = []
        widget.restoreWindowPosition()
        check(widget.panel.frame == original && saved().placement == preference, "ignore empty screen snapshot")
        screens = [builtIn]
        widget.restoreWindowPosition()
        check(builtIn.work.contains(widget.panel.frame), "window remains usable while monitor is absent")
        widget.perform(.motion)
        widget.perform(.motion)
        check(saved().origin == original.origin && saved().placement == preference, "fallback is not a user move")

        let restarted = makeWidget()
        check(builtIn.work.contains(restarted.panel.frame), "restart without the external display")
        screens = [builtIn, other, left]
        restarted.restoreWindowPosition()
        check(
            restarted.panel.frame == original.offsetBy(dx: -1840, dy: -1240),
            "identify rearranged monitor even when another one occupies its previous coordinates")
        screens = [upper, builtIn]
        widget.restoreWindowPosition()
        check(widget.panel.frame == original, "restore exact location when display order changes")
        let smaller = CGRect(x: -1280, y: -300, width: 1280, height: 720)
        screens = [builtIn, WidgetDisplay(id: upper.id, frame: smaller, work: smaller)]
        widget.restoreWindowPosition()
        let projected = widget.panel.frame
        check(
            smaller.contains(projected) && projected.midX > smaller.midX && projected.midY > smaller.midY,
            "keep relative position through resolution changes")
        screens = [WidgetDisplay(id: upper.id, frame: bounds, work: bounds.insetBy(dx: 200, dy: 150))]
        widget.restoreWindowPosition()
        check(screens[0].work.contains(widget.panel.frame), "temporary work area still contains window")
        screens = [builtIn, upper]
        widget.restoreWindowPosition()
        check(widget.panel.frame == original && saved().placement == preference, "restore after temporary clipping")

        // A screen can come back after the final wake callback, long after a one-shot retry.
        if ProcessInfo.processInfo.environment["WEEKLY_MOCK_CLI"] == "1" {
            let sleep = Notification(name: NSWorkspace.screensDidSleepNotification)
            widget.sleeping(sleep)
            screens = [builtIn]
            widget.applicationDidChangeScreenParameters(changed)
            widget.restoreWindowPosition()
            check(widget.asleep && widget.panel.frame == original, "ignore layout changes while asleep")
            widget.waking(Notification(name: NSWorkspace.didWakeNotification))
            check(!widget.asleep && builtIn.work.contains(widget.panel.frame), "wake before external display")
            settle()
            screens = [builtIn, upper]
            widget.applicationDidChangeScreenParameters(changed)
            settle()
            check(widget.panel.frame == original, "late reconnect restores without another sleep")
            widget.panel.setFrameOrigin(CGPoint(x: 60, y: 80))
            widget.waking(Notification(name: NSWorkspace.sessionDidBecomeActiveNotification))
            settle()
            check(widget.panel.frame == original, "session unlock repairs an AppKit move without sleep")
            widget.sleeping(sleep)
        }

        // A deliberate drag on the fallback display supersedes even a pending restore.
        screens = [builtIn]
        restarted.restoreWindowPosition()
        let moved = CGRect(x: 260, y: 350, width: 224, height: 224)
        restarted.applicationDidChangeScreenParameters(changed)
        restarted.panel.setFrame(moved, display: false)
        restarted.finishMove()
        screens = [builtIn, upper]
        settle()
        check(restarted.panel.frame == moved && saved().placement?.id == builtIn.id, "manual move wins on reconnect")
        check(makeWidget().panel.frame == moved, "preserve deliberate drag across relaunch")

        reset()
        screens = [builtIn]
        let legacy = makeWidget()
        legacy.perform(.motion)
        check(saved().placement == nil && saved().origin == original.origin, "defer migration of offscreen origin")
        screens = [builtIn, upper]
        legacy.restoreWindowPosition()
        check(legacy.panel.frame == original && saved().placement?.id == upper.id, "finish migration on reconnect")

        for edge in [Edge.left, .right, .top, .bottom] {
            let docked = edge.place(original, in: upper.work)
            reset(docked, edge: edge)
            let pinned = makeWidget()
            screens = [builtIn]
            pinned.restoreWindowPosition()
            check(
                pinned.edge == edge && Edge.nearest(pinned.panel.frame, builtIn.work) == edge,
                "keep docked side on fallback \(edge)")
            screens = [builtIn, upper]
            pinned.restoreWindowPosition()
            check(pinned.panel.frame == docked, "restore docked location \(edge)")
        }

        // Tucking must not turn the 10-point tab into the saved window. Use a position
        // away from the real pointer so the menu's normal hover guard stays in effect.
        let distant = bounds.offsetBy(dx: -12_000, dy: 8_000)
        let remote = WidgetDisplay(id: upper.id, frame: distant, work: distant)
        let expanded = Edge.right.place(original.offsetBy(dx: -12_000, dy: 8_000), in: remote.work)
        reset(expanded, edge: .right)
        screens = [builtIn, remote]
        let tab = makeWidget()
        tab.scheduleHide(0)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
        check(tab.tucked && tab.panel.frame == Edge.right.handle(expanded, in: remote.work), "tuck on external display")
        screens = [builtIn]
        tab.restoreWindowPosition()
        check(
            tab.tucked && tab.panel.frame.maxX == builtIn.work.maxX && builtIn.work.contains(tab.panel.frame),
            "temporary tab stays on the visible edge")
        screens = [builtIn, upper]
        tab.restoreWindowPosition()
        let expected = expanded.offsetBy(dx: 12_000, dy: -8_000)
        check(
            tab.tucked && tab.panel.frame == Edge.right.handle(expected, in: upper.work),
            "tab follows returning display")
        tab.reveal()
        tab.cancelHide()
        tab.panel.orderOut(nil)
        check(tab.panel.frame == expected && saved().origin == expanded.origin, "restore the full window, not the tab")

        screens = [builtIn, upper]
        reset()
        let resized = makeWidget()
        screens = [builtIn]
        resized.restoreWindowPosition()
        resized.previewOrbSize(OrbSize(147))
        resized.finishOrbResize()
        screens = [builtIn, upper]
        resized.restoreWindowPosition()
        let around = CGPoint(x: original.midX, y: original.midY)
        let resizedBox = OrbSize(147).frame(around: around, in: upper.work, edge: .free)
        let nativeBox = CGRect(
            origin: CGPoint(x: floor(resizedBox.minX), y: floor(resizedBox.minY)), size: resizedBox.size)
        check(
            saved().placement?.frame(on: upper, size: resizedBox.size, mode: .ball, edge: .free) == resizedBox,
            "preserve exact half-point center independently of the panel")
        check(
            resized.panel.frame == nativeBox && saved().placement?.id == upper.id, "resize without adopting fallback")
        let fromDisk = makeWidget()
        check(fromDisk.panel.frame == nativeBox, "restore pixel-aligned panel after resize and restart")
        fromDisk.previewOrbSize(OrbSize(200))
        fromDisk.finishOrbResize()
        check(fromDisk.panel.frame == original, "odd to even size round trip has no drift")

        let card = CGRect(x: 1200, y: 1500, width: 280, height: 158)
        let placement = WidgetPlacement(frame: card, on: upper, mode: .card)
        let fitted = placement.frame(on: left, size: Layout.card.size, mode: .card, edge: .free)
        check(
            fitted.maxY == card.maxY - 1240 && fitted.minX == card.minX - 1840, "card retains top edge after remeasure")
        check(WidgetPlacement(id: "invalid", center: CGPoint(x: -1, y: 2)) == nil, "ignore invalid placement")
    }
}
