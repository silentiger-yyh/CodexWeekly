import AppKit
import ServiceManagement

enum Layout: String, CaseIterable {
    case ball, card, compact
    var size: CGSize {
        switch self {
        case .ball: return CGSize(width: 112, height: 112)
        case .card: return CGSize(width: 370, height: 186)
        case .compact: return CGSize(width: 334, height: 90)
        }
    }
    var next: Layout { self == .ball ? .card : self == .card ? .compact : .ball }
}
enum Edge: String {
    case free, left, right, top, bottom
    var vertical: Bool { self == .left || self == .right }
    static func nearest(_ box: CGRect, _ area: CGRect) -> Edge {
        let gaps: [(Edge, CGFloat)] = [(.left, abs(box.minX-area.minX)), (.right, abs(area.maxX-box.maxX)),
                                       (.bottom, abs(box.minY-area.minY)), (.top, abs(area.maxY-box.maxY))]
        return gaps.filter { $0.1 <= 14 }.min { $0.1 < $1.1 }?.0 ?? .free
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
        return place(CGRect(x: full.midX-size.width/2, y: full.midY-size.height/2,
                            width: size.width, height: size.height), in: area)
    }
}

final class WidgetView: NSView {
    weak var owner: MacWidget?
    private var tracking: NSTrackingArea?
    private var down: CGPoint?
    private var anchor = CGPoint.zero
    private var moved = false
    private var orb: MacOrb?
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
        if owner.mode != .ball {
            let p = convert(event.locationInWindow, from: nil)
            if p.y > bounds.height-39 && p.x > bounds.width-88 {
                if p.x < bounds.width-47 { owner.sync() } else { owner.changeMode(owner.mode.next) }
                return
            }
        }
        down = NSEvent.mouseLocation
        anchor = owner.panel.frame.origin
        moved = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = down else { return }
        let p = NSEvent.mouseLocation
        let dx = p.x-start.x, dy = p.y-start.y
        if abs(dx)+abs(dy) < 3 && !moved { return }
        moved = true
        owner?.panel.setFrameOrigin(CGPoint(x: anchor.x+dx, y: anchor.y+dy))
    }
    override func mouseUp(with event: NSEvent) {
        guard down != nil else { return }
        down = nil
        if moved { owner?.finishMove() }
        owner?.scheduleHide()
    }
    override func rightMouseDown(with event: NSEvent) {
        guard let owner = owner else { return }
        NSMenu.popUpContextMenu(owner.menu, with: event, for: self)
    }
    func refresh() {
        guard let owner = owner else { return }
        let ball = owner.mode == .ball && !owner.tucked && !owner.hidden
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let old = orb, old.theme != owner.theme {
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
        if ball {
            orb?.show(owner.quota, now: Date(), scale: window?.backingScaleFactor ?? 2)
        }
        updatePlayback()
        CATransaction.commit()
        if owner.hidden { return }
        toolTip = owner.tucked ? nil : owner.tip
        needsDisplay = true
    }
    func updatePlayback() {
        guard let owner, let orb else { return }
        let visible = owner.mode == .ball && !owner.tucked && !owner.hidden &&
            owner.panel.occlusionState.contains(.visible)
        orb.setRunning(visible && owner.animate && owner.quota != nil && !owner.asleep)
    }
    private func fill(_ rect: NSRect, _ radius: CGFloat, _ color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }
    private func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: NSColor) {
        color.setFill()
        NSBezierPath(ovalIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r)).fill()
    }
    private func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat,
                      _ color: NSColor = .white, _ weight: NSFont.Weight = .medium) {
        (s as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [
            .foregroundColor: color, .font: NSFont.systemFont(ofSize: size, weight: weight)])
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        guard let w = owner else { return }
        let mint = rgb(0x70e5c1), gold = rgb(0xffca61), muted = rgb(0xa7b4c7)
        if w.tucked {
            fill(bounds, 5, rgb(0x1b232b))
            fill(bounds.insetBy(dx: w.edge.vertical ? 3.5 : 15, dy: w.edge.vertical ? 15 : 3.5), 1.5, mint)
            return
        }
        if w.mode == .ball { return }
        let compact = w.mode == .compact
        let title = compact ? "Codex 周额度剩余" + w.value : "Codex 周额度"
        let width = bounds.width, height = bounds.height
        fill(bounds, 18, rgb(0x64748c, 0.86))
        fill(bounds.insetBy(dx: 1, dy: 1), 17, rgb(0x131b27, 0.98))
        text(title, 18, height-31, 15, .white, .semibold)
        text("↻", width-77, height-32, 18, muted)
        text(compact ? "◉" : "↔", width-41, height-31, 16, mint)
        let y: CGFloat = compact ? 38 : 69
        let length = width-40
        fill(CGRect(x: 20, y: y-4, width: length, height: 8), 4, rgb(0x344052))
        if !compact {
            text(w.value, 18, 94, 36, .white, .semibold)
            text("剩余", 19, 85, 11, muted)
            text(w.untilReset, 213, 107, 14)
            text(w.quota == nil ? "" : "距离重置", 213, 88, 11, muted)
            text(w.resetLabel, 19, 14, 12, muted)
            if w.stale { text("缓存", width-46, 14, 12, gold) }
        }
        guard let q = w.quota else {
            if compact { text(w.resetLabel, 19, 9, 12, muted) }
            return
        }
        let remaining = length*CGFloat(q.left/100)
        let target = q.target(Date())
        let x = 20+length*CGFloat(target/100)
        if remaining > 0 {
            fill(CGRect(x: 20, y: y-4, width: remaining, height: 8), min(4, remaining/2), mint)
        }
        dot(x, y, 5, gold)
        if remaining > 0 { dot(20+remaining, y, 2.6, .white) }
        let label = WeeklyQuota.percent(target)
        let labelWidth = (label as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium)]).width
        text(label, min(width-10-labelWidth, max(10,x-labelWidth/2)), y-24, 11, gold)
    }
}

final class MacWidget: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
    let menu = NSMenu()
    private let view = WidgetView()
    private var status: NSStatusItem!
    private let prefs = UserDefaults.standard
    private var full = CGRect.zero
    private var hideTimer: Timer?, pollTimer: Timer?, expiry: Timer?
    private var menuOpen = false, syncing = false, blockCache = false
    private var pinned = true, autoHide = true
    private var error: String?
    private(set) var quota: WeeklyQuota?
    private(set) var mode = Layout.ball
    private(set) var theme = OrbTheme.neon
    private(set) var edge = Edge.free
    private(set) var tucked = false, hidden = false, animate = true, asleep = false, stale = false
    private(set) var value = "–", tip = "", resetLabel = "", untilReset = ""
    private var area: CGRect {
        panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
    }
    func applicationDidFinishLaunching(_ note: Notification) {
        prefs.register(defaults: ["pin": true, "autoHide": true, "motion": true])
        pinned = prefs.bool(forKey: "pin")
        autoHide = prefs.bool(forKey: "autoHide")
        animate = prefs.bool(forKey: "motion")
        theme = OrbTheme(saved: prefs.string(forKey: "orbTheme"))
        mode = Layout(rawValue: prefs.string(forKey: "mode") ?? "") ?? .ball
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
        panel.contentView = view
        NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged(_:)),
            name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        menu.delegate = self
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = NSImage(systemSymbolName: "circle.dashed.inset.filled", accessibilityDescription: "Codex 周额度")
        if status.button?.image == nil { status.button?.title = "周" }
        status.menu = menu
        rebuildMenu()
        let visible = area
        full = CGRect(x: visible.maxX-mode.size.width-18, y: visible.maxY-mode.size.height-42,
                      width: mode.size.width, height: mode.size.height)
        if let saved = prefs.string(forKey: "origin") { full.origin = NSPointFromString(saved) }
        let centerPoint = CGPoint(x: full.midX, y: full.midY)
        let screen = NSScreen.screens.first { $0.visibleFrame.contains(centerPoint) }
        full = edge.place(full, in: screen?.visibleFrame ?? visible)
        reveal()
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
        guard status != nil else { return }
        full = edge.place(full, in: area)
        if !hidden { applyFrame() }
    }
    @objc private func sleeping(_ note: Notification) {
        asleep = true
        cancelHide()
        view.refresh()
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
        prefs.set(edge.rawValue, forKey: "edge")
        prefs.set(animate, forKey: "motion")
        prefs.set(theme.rawValue, forKey: "orbTheme")
        prefs.set(pinned, forKey: "pin")
        prefs.set(autoHide, forKey: "autoHide")
    }
    func cancelHide() { hideTimer?.invalidate(); hideTimer = nil }
    func scheduleHide(_ delay: Double = 0.7) {
        cancelHide()
        guard !hidden && !tucked && !menuOpen && !asleep && autoHide && edge != .free && !view.dragging else { return }
        hideTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self, !self.panel.frame.contains(NSEvent.mouseLocation),
                  !self.view.dragging && !self.menuOpen else { return }
            self.tucked = true
            self.applyFrame()
        }
    }
    private func applyFrame() {
        panel.level = (pinned || tucked) ? .floating : .normal
        panel.setFrame(tucked ? edge.handle(full, in: area) : full, display: false)
        view.refresh()
    }
    func finishMove() {
        edge = autoHide ? Edge.nearest(panel.frame, area) : .free
        full = edge.place(panel.frame, in: area)
        applyFrame()
        save()
    }
    func reveal() {
        hidden = false
        tucked = false
        applyFrame()
        panel.orderFrontRegardless()
        scheduleHide(1.5)
    }
    func changeMode(_ new: Layout) {
        let center = CGPoint(x: full.midX, y: full.midY)
        mode = new
        full = edge.place(CGRect(x: center.x-mode.size.width/2, y: center.y-mode.size.height/2,
                                 width: mode.size.width, height: mode.size.height), in: area)
        reveal()
        save()
    }
    func sync() {
        guard !syncing && !asleep else { return }
        syncing = true
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: WeeklyQuota.interval, repeats: true) { [weak self] _ in self?.sync() }
        pollTimer?.tolerance = 0.3
        update()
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
        expiry?.invalidate()
        value = "–"
        untilReset = ""
        stale = false
        resetLabel = syncing ? "正在读取周额度" : error ?? "等待新周期额度"
        tip = resetLabel
        if let q = quota {
            value = WeeklyQuota.percent(q.left)
            let formatter = DateFormatter()
            formatter.dateFormat = "M月d日 HH:mm"
            resetLabel = formatter.string(from: q.reset) + " 重置"
            let minutes = Int(q.reset.timeIntervalSince(now)/60)
            untilReset = minutes >= 1440 ? "\(minutes/1440) 天 \(minutes/60%24) 小时" :
                         minutes >= 60 ? "\(minutes/60) 小时 \(minutes%60) 分钟" :
                         minutes == 0 ? "不到 1 分钟" : "\(minutes) 分钟"
            stale = error != nil || now.timeIntervalSince(q.observed) >= 120
            tip = "剩余 \(value) · 匀速 \(WeeklyQuota.percent(q.target(now)))\n" + resetLabel + (stale ? " · 缓存" : "")
            expiry = Timer.scheduledTimer(withTimeInterval: max(0.1, q.reset.timeIntervalSinceNow), repeats: false) { [weak self] _ in
                self?.update()
                self?.sync()
            }
        }
        status.button?.toolTip = tip
        if !tucked && !hidden && !asleep { view.refresh() }
    }
    func menuWillOpen(_ menu: NSMenu) { menuOpen = true; cancelHide() }
    func menuDidClose(_ menu: NSMenu) { menuOpen = false; scheduleHide() }
    func menuNeedsUpdate(_ menu: NSMenu) { rebuildMenu() }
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
        add(hidden || tucked ? "显示小窗" : "隐藏到菜单栏", 0)
        add("立即同步", 1, enabled: !syncing)
        menu.addItem(.separator())
        add("卡片模式", 2, mode == .card)
        add("悬浮窗模式", 3, mode == .compact)
        add("悬浮球模式", 4, mode == .ball)
        menu.addItem(.separator())
        let themes = NSMenu(title: "悬浮球主题")
        for option in OrbTheme.allCases {
            let item = NSMenuItem(title: option.title, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            item.state = option == theme ? .on : .off
            item.image = option.icon
            themes.addItem(item)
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
            else { hidden = true; cancelHide(); view.refresh(); panel.orderOut(nil) }
        case 1: sync()
        case 2: changeMode(.card)
        case 3: changeMode(.compact)
        case 4: changeMode(.ball)
        case 5: animate.toggle(); view.refresh()
        case 6:
            autoHide.toggle()
            edge = autoHide ? Edge.nearest(full, area) : .free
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
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--self-test") { MacChecks.run(); return }
        let delegate = MacWidget()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
