import AppKit
import QuartzCore
import ServiceManagement

enum Layout: String, CaseIterable {
    case ball, card

    init(saved: String?) {
        // Migrate the old one-line window to the full quota card.
        self = saved == "compact" ? .card : saved.flatMap(Self.init(rawValue:)) ?? .ball
    }
    var size: CGSize {
        switch self {
        case .ball: return CGSize(width: 112, height: 112)
        case .card: return CGSize(width: QuotaPanel.width, height: 109)
        }
    }
    var next: Layout { self == .ball ? .card : .ball }
}
enum Edge: String {
    case free, left, right, top, bottom
    var vertical: Bool { self == .left || self == .right }
    static func nearest(_ box: CGRect, _ area: CGRect) -> Edge {
        guard box.intersects(area) else { return .free }
        // Dragging by the center can leave half the window beyond the edge.
        // Negative gaps mean the window has already reached that edge.
        let gaps: [(Edge, CGFloat)] = [(.left, box.minX-area.minX), (.right, area.maxX-box.maxX),
                                       (.bottom, box.minY-area.minY), (.top, area.maxY-box.maxY)]
        guard let (edge, gap) = gaps.min(by: { $0.1 < $1.1 }), gap <= 16 else { return .free }
        return edge
    }
    static func dock(_ box: CGRect, in area: CGRect, enabled: Bool, keeping saved: Edge = .free) -> (edge: Edge, frame: CGRect) {
        // Earlier builds sometimes saved a flush position as free. Recheck it
        // on launch, but preserve an explicit side when restoring a corner.
        let edge: Edge
        if !enabled { edge = .free }
        else if saved != .free { edge = saved }
        else { edge = nearest(box, area) }
        return (edge, edge.place(box, in: area))
    }
    func place(_ frame: CGRect, in a: CGRect) -> CGRect {
        var r = frame
        r.origin.x = max(a.minX, min(r.minX, a.maxX-r.width))
        r.origin.y = max(a.minY, min(r.minY, a.maxY-r.height))
        switch self {
        case .left: r.origin.x = a.minX
        case .right: r.origin.x = a.maxX-r.width
        case .top: r.origin.y = a.maxY-r.height
        case .bottom: r.origin.y = a.minY
        case .free: break
        }
        return r
    }
    func handle(_ full: CGRect, in area: CGRect) -> CGRect {
        let size = vertical ? CGSize(width: 10, height: 58) : CGSize(width: 58, height: 10)
        return place(CGRect(x: floor(full.midX-size.width/2), y: floor(full.midY-size.height/2),
                            width: size.width, height: size.height), in: area)
    }
    func slideOffset(for size: CGSize) -> CGPoint {
        switch self {
        case .left: return CGPoint(x: -size.width, y: 0)
        case .right: return CGPoint(x: size.width, y: 0)
        case .top: return CGPoint(x: 0, y: size.height)
        case .bottom: return CGPoint(x: 0, y: -size.height)
        case .free: return .zero
        }
    }
}

final class WidgetView: NSView {
    weak var owner: MacWidget?
    private var tracking: NSTrackingArea?
    private var down: CGPoint?
    private var anchor = CGPoint.zero
    private var moved = false
    private var orb: MacOrb?
    private var handleVisible = false
    private var slideID = 0
    var dragging: Bool { down != nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = tracking { removeTrackingArea(old) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .mouseMoved,
                                  .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }
    override func mouseEntered(with event: NSEvent) {
        owner?.cancelHide()
        if owner?.tucked == true { owner?.reveal() }
    }
    override func mouseExited(with event: NSEvent) {
        orb?.hover(nil)
        owner?.scheduleHide()
    }
    override func mouseMoved(with event: NSEvent) {
        orb?.hover(convert(event.locationInWindow, from: nil))
    }
    override func mouseDown(with event: NSEvent) {
        guard let owner = owner else { return }
        owner.cancelHide()
        if owner.tucked { owner.reveal(); return }
        if event.clickCount == 2 { owner.changeMode(owner.mode.next); return }
        down = NSEvent.mouseLocation
        anchor = owner.panel.frame.origin
        moved = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = down else { return }
        let p = NSEvent.mouseLocation
        let dx = p.x-start.x, dy = p.y-start.y
        if abs(dx)+abs(dy) < 3 && !moved { return }
        if !moved { owner?.closeDetails() }
        moved = true
        owner?.move(to: CGPoint(x: anchor.x+dx, y: anchor.y+dy), pointer: p)
    }
    override func mouseUp(with event: NSEvent) {
        guard down != nil else { return }
        down = nil
        if moved {
            owner?.finishMove()
        } else if owner?.mode == .ball {
            owner?.toggleOrbDetails()
        }
        owner?.scheduleHide()
    }
    override func rightMouseDown(with event: NSEvent) {
        guard let owner = owner else { return }
        owner.closeDetails()
        NSMenu.popUpContextMenu(owner.menu, with: event, for: self)
    }
    func refresh() {
        guard let owner = owner else { return }
        let ball = owner.mode == .ball && !owner.tucked && !owner.hidden
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Keep the paused scene across a short edge slide, but don't retain
        // its textures or native pixel buffers in card or menu-bar mode.
        if let old = orb, old.theme != owner.theme || owner.mode != .ball || owner.hidden {
            old.setRunning(false)
            old.root.removeFromSuperlayer()
            orb = nil
        }
        if ball && orb == nil {
            let art = MacOrb(theme: owner.theme)
            layer?.addSublayer(art.root)
            orb = art
        }
        orb?.root.isHidden = !ball
        if ball && !owner.asleep {
            orb?.show(owner.quota, now: Date(), scale: window?.backingScaleFactor ?? 2)
        }
        updatePlayback()
        CATransaction.commit()
        let tip = ball ? owner.tip : nil
        if toolTip != tip { toolTip = tip }
        // The orb is a sublayer. draw(_:) is only needed for the edge tab.
        if handleVisible != owner.tucked {
            handleVisible = owner.tucked
            needsDisplay = true
        }
    }
    func updatePlayback() {
        guard let owner, let orb else { return }
        let visible = owner.mode == .ball && !owner.tucked && !owner.hidden &&
            owner.panel.occlusionState.contains(.visible)
        orb.setRunning(visible && owner.animate && owner.quota != nil && !owner.asleep)
    }
    // Slide the artwork inside the window. Moving the window itself would
    // let it escape onto a neighboring screen or intercept clicks there.
    func slide(at edge: Edge, hiding: Bool, completion: (() -> Void)? = nil) {
        let key = "edgeSlide"
        slideID += 1
        let id = slideID
        guard let layer, edge != .free, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            layer?.removeAnimation(forKey: key)
            completion?()
            return
        }
        let offset = edge.slideOffset(for: bounds.size)
        let outside = CATransform3DMakeTranslation(offset.x, offset.y, 0)
        let resting = hiding ? CATransform3DIdentity : outside
        let start = layer.animation(forKey: key) == nil ? resting : (layer.presentation()?.sublayerTransform ?? resting)
        let end = hiding ? outside : CATransform3DIdentity
        let distance = hypot(end.m41 - start.m41, end.m42 - start.m42)
        guard distance > 0.5 else {
            layer.removeAnimation(forKey: key)
            completion?()
            return
        }
        let motion = CABasicAnimation(keyPath: "sublayerTransform")
        motion.fromValue = NSValue(caTransform3D: start)
        motion.toValue = NSValue(caTransform3D: end)
        motion.duration = (hiding ? 0.32 : 0.26) * sqrt(distance / hypot(offset.x, offset.y))
        motion.timingFunction = hiding
            ? CAMediaTimingFunction(controlPoints: 0.38, 0, 0.24, 1)
            : CAMediaTimingFunction(controlPoints: 0.24, 0.22, 0.22, 1)
        motion.fillMode = .both
        motion.isRemovedOnCompletion = false
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            // A quick re-entry can reverse the slide before this callback runs.
            guard let self, self.slideID == id else { return }
            self.layer?.removeAnimation(forKey: key)
            completion?()
        }
        layer.add(motion, forKey: key)
        CATransaction.commit()
    }
    private func fill(_ rect: NSRect, _ radius: CGFloat, _ color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        guard let w = owner, w.tucked else { return }
        fill(bounds, 5, rgb(0x1b232b))
        fill(bounds.insetBy(dx: w.edge.vertical ? 3.5 : 15, dy: w.edge.vertical ? 15 : 3.5), 1.5, rgb(0x70e5c1))
    }
}

@MainActor
final class MacWidget: NSObject, NSApplicationDelegate, NSMenuDelegate, NSPopoverDelegate {
    let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
    let menu = NSMenu()
    private let view = WidgetView()
    private var status: NSStatusItem?
    private let details = NSPopover()
    private var desktopCard: DesktopCard?
    private let prefs = UserDefaults.standard
    private var full = CGRect.zero
    private var hideTimer: Timer?, pollTimer: Timer?, expiry: Timer?
    private var slidingOut = false
    private var menuOpen = false, syncing = false, blockCache = false
    private var pinned = true, autoHide = true
    private var error: String?
    private(set) var quota: WeeklyQuota?
    private(set) var mode = Layout.ball
    private(set) var theme = OrbTheme.neon
    private(set) var edge = Edge.free
    private(set) var tucked = false, hidden = false, animate = true, asleep = false, stale = false
    private(set) var tip = ""
    private var area: CGRect {
        panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
    }
    func applicationDidFinishLaunching(_ note: Notification) {
        prefs.register(defaults: ["pin": true, "autoHide": true, "motion": true])
        pinned = prefs.bool(forKey: "pin")
        autoHide = prefs.bool(forKey: "autoHide")
        animate = prefs.bool(forKey: "motion")
        theme = OrbTheme(saved: prefs.string(forKey: "orbTheme"))
        let savedMode = prefs.string(forKey: "mode")
        mode = Layout(saved: savedMode)
        if let savedMode, savedMode != mode.rawValue { prefs.set(mode.rawValue, forKey: "mode") }
        if autoHide { edge = Edge(rawValue: prefs.string(forKey: "edge") ?? "") ?? .free }
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.hasShadow = false
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        view.owner = self
        view.wantsLayer = true
        view.layer?.masksToBounds = true
        panel.contentView = view
        NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged(_:)),
            name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        menu.delegate = self
        details.delegate = self
        details.behavior = .transient
        details.animates = false
        let visible = area
        full = CGRect(x: visible.maxX-mode.size.width-18, y: visible.maxY-mode.size.height-42,
                      width: mode.size.width, height: mode.size.height)
        if let saved = prefs.string(forKey: "origin") { full.origin = NSPointFromString(saved) }
        let centerPoint = CGPoint(x: full.midX, y: full.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(centerPoint) }
        let restored = Edge.dock(full, in: screen?.visibleFrame ?? visible, enabled: autoHide, keeping: edge)
        if restored.edge != edge { prefs.set(restored.edge.rawValue, forKey: "edge") }
        (edge, full) = restored
        if prefs.bool(forKey: "menuOnly") { hideToMenu() } else { reveal() }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleeping), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(waking), name: NSWorkspace.screensDidWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(waking), name: NSWorkspace.didWakeNotification, object: nil)
        sync()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        reveal()
        return true
    }
    @objc private func visibilityChanged(_ note: Notification) { view.updatePlayback() }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard view.owner != nil else { return }
        full = edge.place(full, in: area)
        if !hidden { applyFrame() }
    }
    @objc private func sleeping(_ note: Notification) {
        guard !asleep else { return }
        asleep = true
        pollTimer?.invalidate()
        pollTimer = nil
        expiry?.invalidate()
        closeDetails()
        cancelHide()
        applyFrame()
    }
    @objc private func waking(_ note: Notification) {
        guard asleep else { return }
        asleep = false
        update()
        scheduleHide()
        sync()
    }
    private func save() {
        prefs.set(NSStringFromPoint(full.origin), forKey: "origin")
        prefs.set(mode.rawValue, forKey: "mode")
        prefs.set(hidden, forKey: "menuOnly")
        prefs.set(edge.rawValue, forKey: "edge")
        prefs.set(animate, forKey: "motion")
        prefs.set(theme.rawValue, forKey: "orbTheme")
        prefs.set(pinned, forKey: "pin")
        prefs.set(autoHide, forKey: "autoHide")
    }
    func cancelHide() {
        hideTimer?.invalidate()
        hideTimer = nil
        if slidingOut {
            slidingOut = false
            view.slide(at: edge, hiding: false)
        }
    }
    private var canHide: Bool {
        autoHide && edge != .free && !hidden && !tucked && !menuOpen &&
            !details.isShown && !asleep && !view.dragging
    }
    func scheduleHide(_ delay: Double = 0.7) {
        cancelHide()
        guard canHide else { return }
        hideTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.canHide, !self.panel.frame.contains(NSEvent.mouseLocation) else { return }
                self.slidingOut = true
                self.view.slide(at: self.edge, hiding: true) { [weak self] in
                    guard let self, self.slidingOut else { return }
                    guard self.canHide, !self.panel.frame.contains(NSEvent.mouseLocation) else {
                        self.cancelHide()
                        return
                    }
                    self.slidingOut = false
                    self.tucked = true
                    self.applyFrame()
                }
            }
        }
    }
    private var content: QuotaPanel {
        let warning = error ?? (stale ? "额度尚未更新。" : nil)
        return QuotaPanel(quota: quota, loading: syncing, error: warning, showsOrb: mode == .ball && !hidden,
                          refresh: { [weak self] in self?.sync() },
                          switchOrb: { [weak self] enabled in
            // Finish the SwiftUI event before removing the hosting view.
            DispatchQueue.main.async {
                self?.changeMode(enabled ? .ball : .card, menuOnly: !enabled)
            }
        })
    }

    private func applyFrame() {
        let onDesktop = mode == .card && !hidden && !tucked && !asleep
        if onDesktop {
            let card: DesktopCard
            let measured: NSSize
            if let current = desktopCard {
                card = current
                measured = card.host.update(content)
            } else {
                card = DesktopCard(content: content)
                view.addSubview(card)
                desktopCard = card
                measured = card.host.fit()
            }
            let size = NSSize(width: measured.width, height: ceil(measured.height))
            card.setFrameSize(size)
            if full.size != size {
                let proposed = CGRect(x: full.minX, y: full.maxY - size.height, width: size.width, height: size.height)
                let screen = NSScreen.screens.first { $0.visibleFrame.contains(CGPoint(x: full.midX, y: full.midY)) }
                full = edge.place(proposed, in: screen?.visibleFrame ?? area)
            }
        } else {
            // Removing the host also stops the one-second countdown.
            desktopCard?.removeFromSuperview()
            desktopCard = nil
        }
        panel.hasShadow = onDesktop
        panel.level = (pinned || tucked) ? .floating : .normal
        let frame = tucked ? edge.handle(full, in: area) : full
        if !view.dragging && panel.frame != frame { panel.setFrame(frame, display: false) }
        view.refresh()
    }

    private func updateStatus() {
        guard hidden || mode == .card else {
            status?.isVisible = false
            return
        }
        if status == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            if let button = item.button {
                button.image = NSImage(systemSymbolName: "gauge.with.dots.needle.50percent", accessibilityDescription: nil)
                button.image?.isTemplate = true
                button.imagePosition = .imageLeading
                button.target = self
                button.action = #selector(statusClick(_:))
                button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            }
            status = item
        }
        status?.isVisible = true
        guard let button = status?.button else { return }
        let value = quota.map { WeeklyQuota.percent($0.left) } ?? "—"
        let title = " " + value + (stale ? " !" : "")
        if button.title != title {
            button.attributedTitle = NSAttributedString(string: title,
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)])
        }
        guard button.toolTip != tip else { return }
        button.toolTip = tip
        button.setAccessibilityLabel("Codex 额度 · " + tip)
    }

    @objc private func statusClick(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true || !hidden {
            closeDetails()
            let y = button.isFlipped ? button.bounds.maxY : button.bounds.minY
            menu.popUp(positioning: nil, at: CGPoint(x: 0, y: y), in: button)
        } else {
            toggleDetails(from: button, edge: .minY)
        }
    }

    func toggleOrbDetails() {
        guard mode == .ball, !hidden, !tucked else { return }
        toggleDetails(from: view, edge: panel.frame.midX < area.midX ? .maxX : .minX)
    }

    private func toggleDetails(from anchor: NSView, edge: NSRectEdge) {
        if details.isShown { closeDetails(); return }
        cancelHide()
        let host = CardHost(rootView: content)
        host.sizingOptions = [.preferredContentSize]
        details.contentViewController = host
        details.contentSize = host.fit()
        // Exclude the ball's transparent margin, matching the original 88 pt anchor.
        let rect = anchor === view ? anchor.bounds.insetBy(dx: 12, dy: 12) : anchor.bounds
        details.show(relativeTo: rect, of: anchor, preferredEdge: edge)
        host.view.window?.makeFirstResponder(nil)
    }

    func closeDetails() { if details.isShown { details.close() } }

    func popoverDidClose(_ notification: Notification) {
        details.contentViewController = nil
        scheduleHide()
    }

    private func hideToMenu() {
        closeDetails()
        hidden = true
        tucked = false
        cancelHide()
        updateStatus()
        applyFrame()
        panel.orderOut(nil)
        save()
    }

    func move(to origin: CGPoint, pointer: CGPoint) {
        // Use the pointer's display even while most of the window is still
        // on the previous one. The Dock and menu bar are outside visibleFrame.
        let work = NSScreen.screens.first { $0.frame.contains(pointer) }?.visibleFrame ?? area
        let box = CGRect(origin: origin, size: panel.frame.size)
        panel.setFrameOrigin(Edge.free.place(box, in: work).origin)
    }
    func finishMove() {
        (edge, full) = Edge.dock(panel.frame, in: area, enabled: autoHide)
        applyFrame()
        save()
    }
    func reveal() {
        let wasTucked = tucked
        closeDetails()
        hidden = false
        tucked = false
        updateStatus()
        applyFrame()
        if wasTucked { view.slide(at: edge, hiding: false) }
        panel.orderFrontRegardless()
        scheduleHide(1.5)
        prefs.set(false, forKey: "menuOnly")
    }
    func changeMode(_ new: Layout, menuOnly: Bool = false) {
        let center = CGPoint(x: full.midX, y: full.midY)
        mode = new
        full = edge.place(CGRect(x: center.x-mode.size.width/2, y: center.y-mode.size.height/2,
                                 width: mode.size.width, height: mode.size.height), in: area)
        if menuOnly { hideToMenu() } else { reveal(); save() }
    }
    func sync() {
        guard !asleep else { return }
        // Re-arm after wake even if the pre-sleep request is still in flight.
        if pollTimer == nil {
            pollTimer = Timer.scheduledTimer(withTimeInterval: WeeklyQuota.interval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync() }
            }
            pollTimer?.tolerance = 0.3
        }
        guard !syncing else { return }
        syncing = true
        pollTimer?.fireDate = Date(timeIntervalSinceNow: WeeklyQuota.interval)
        // Loading only changes the card's refresh button when a reading exists.
        if (quota?.reset ?? .distantPast) <= Date() || desktopCard != nil || details.isShown { update() }
        let fallback = !blockCache
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = MacSource.fetch()
            var cached: WeeklyQuota?
            if case .unavailable = result, fallback { cached = MacSource.cached() }
            let local = cached
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.syncing = false
                switch result {
                case .current(let q):
                    self.quota = q
                    self.blockCache = false
                    self.error = nil
                case .noWeek:
                    self.blockCache = true
                    self.quota = nil
                    self.error = "当前账户没有周额度"
                case .unavailable(let message):
                    if let q = local, q.observed > (self.quota?.observed ?? .distantPast) { self.quota = q }
                    self.error = message
                }
                self.update()
            }
        }
    }
    private func update() {
        let now = Date()
        if let q = quota, q.reset <= now { quota = nil }
        if expiry?.fireDate != quota?.reset || asleep {
            expiry?.invalidate()
            expiry = nil
        }
        stale = false
        tip = syncing ? "正在读取周额度" : error ?? "等待新周期额度"
        if let q = quota {
            stale = error != nil || now.timeIntervalSince(q.observed) >= 120
            tip = "剩余 \(WeeklyQuota.percent(q.left)) · 匀速 \(WeeklyQuota.percent(q.target(now)))\n" +
                resetFormat.string(from: q.reset) + " 重置" + (stale ? " · 缓存" : "")
            if !asleep && expiry?.isValid != true {
                let timer = Timer(fire: q.reset, interval: 0, repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.update()
                        self?.sync()
                    }
                }
                expiry = timer
                RunLoop.main.add(timer, forMode: .common)
            }
        }
        updateStatus()
        if !tucked && !hidden && !asleep {
            if mode == .ball { view.refresh() }
            else { applyFrame() }
        }
        if details.isShown, let host = details.contentViewController as? CardHost {
            details.contentSize = host.update(content)
        }
    }
    func menuWillOpen(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        menuOpen = true
        cancelHide()
    }
    func menuDidClose(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        menuOpen = false
        scheduleHide()
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === self.menu { rebuildMenu(); return }
        for item in menu.items where item.image == nil {
            if let id = item.representedObject as? String, let option = OrbTheme(rawValue: id) {
                item.image = ThemePreview.icon(for: option)
            }
        }
    }
    private func rebuildMenu() {
        menu.removeAllItems()
        menu.autoenablesItems = false
        func add(_ title: String, _ tag: Int, _ checked: Bool = false, enabled: Bool = true) {
            let item = NSMenuItem(title: title, action: #selector(command(_:)), keyEquivalent: "")
            item.tag = tag
            item.target = self
            item.state = checked ? .on : .off
            item.isEnabled = enabled
            menu.addItem(item)
        }
        add(hidden || tucked ? "显示到桌面" : "隐藏到菜单栏", 0)
        add("立即同步", 1, enabled: !syncing)
        menu.addItem(.separator())
        add("卡片模式", 2, mode == .card)
        add("悬浮球模式", 4, mode == .ball)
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
                item.state = option == theme ? .on : .off
                themes.addItem(item)
            }
        }
        menu.addItem(withTitle: themes.title, action: nil, keyEquivalent: "").submenu = themes
        add("悬浮球动效", 5, animate)
        add("贴边自动隐藏", 6, autoHide)
        add("保持置顶", 7, pinned)
        add("移到屏幕右上角", 8)
        let login = SMAppService.mainApp.status
        add(login == .requiresApproval ? "登录时启动（等待系统批准）" : "登录时启动", 9, login == .enabled)
        menu.addItem(.separator())
        add("退出", 10)
    }
    @objc private func selectTheme(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String, let selected = OrbTheme(rawValue: id) else { return }
        theme = selected
        changeMode(.ball)
    }
    @objc private func command(_ sender: NSMenuItem) {
        switch sender.tag {
        case 0:
            if hidden || tucked { reveal() }
            else { hideToMenu() }
        case 1: sync()
        case 2: changeMode(.card)
        case 4: changeMode(.ball)
        case 5: animate.toggle(); view.refresh()
        case 6:
            autoHide.toggle()
            (edge, full) = Edge.dock(full, in: area, enabled: autoHide)
            reveal()
        case 7: pinned.toggle(); applyFrame()
        case 8:
            let a = NSScreen.main?.visibleFrame ?? area
            edge = .free
            full.origin = CGPoint(x: a.maxX-full.width-18, y: a.maxY-full.height-42)
            reveal()
        case 9:
            let login = SMAppService.mainApp
            do {
                if login.status == .enabled { try login.unregister() }
                else if login.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                else { try login.register() }
            } catch { NSAlert(error: error).runModal() }
        case 10: NSApp.terminate(nil)
        default: return
        }
        save()
    }
}

@main
struct MacMain {
    @MainActor
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--self-test") { MacChecks.run(); return }
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--build-theme-icons" {
            do { try ThemePreview.writeIcons(to: URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)) }
            catch { fputs("Cannot build theme icons: \(error)\n", stderr); exit(1) }
            return
        }
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--preview-themes" {
            guard let png = ThemePreview.sheet() else { exit(1) }
            do { try png.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: .atomic) }
            catch { fputs("Cannot save theme preview: \(error)\n", stderr); exit(1) }
            return
        }
        let delegate = MacWidget()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
