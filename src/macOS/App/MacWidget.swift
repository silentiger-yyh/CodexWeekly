import AppKit

@MainActor
final class MacWidget: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let loginItem = LoginItem()
    let panel = WidgetPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
    private let view = WidgetView()
    private let status = StatusItem()
    private let details = NSPopover()
    private let monitor = QuotaMonitor()
    private lazy var menuController = WidgetMenu(owner: self)
    private var desktopCard: DesktopCard?
    private var settings: WidgetSettings
    private var hoveredTheme: OrbTheme?
    private var full = CGRect.zero
    private var resizeCenter: CGPoint?
    private var hideTimer: Timer?
    private var slidingOut = false
    private(set) var tucked = false
    private(set) var hidden = false
    private(set) var tip = ""
    private var stale = false

    init(defaults: UserDefaults = .standard) {
        settings = WidgetSettings(defaults: defaults)
        super.init()
        monitor.onChange = { [weak self] change in self?.update(change) }
    }

    var menu: NSMenu { menuController.menu }
    var menuStyle: WidgetMenuStyle {
        get { settings.menuStyle }
        set { settings.menuStyle = newValue }
    }
    var syncing: Bool { monitor.syncing }
    var asleep: Bool { monitor.suspended }
    var quota: WeeklyQuota? { monitor.state.quota }
    var mode: Layout { settings.mode }
    var theme: OrbTheme { settings.theme }
    var displayedTheme: OrbTheme { hoveredTheme ?? theme }
    var showsOrb: Bool { mode == .ball && !hidden && !tucked }
    var orbSize: OrbSize { settings.orbSize }
    private var layoutSize: CGSize { mode == .ball ? orbSize.canvas : mode.size }
    var edge: Edge { settings.edge }
    var animate: Bool { settings.animate }
    var autoHide: Bool { settings.autoHide }
    var pinned: Bool { settings.pinned }

    private var area: CGRect {
        panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
    }
    func applicationDidFinishLaunching(_ note: Notification) {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.hasShadow = false
        panel.acceptsMouseMovedEvents = true
        panel.onContextMenu = { [weak self] point in self?.showMenu(at: point) }
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        view.owner = self
        view.wantsLayer = true
        view.layer?.masksToBounds = true
        panel.contentView = view
        NotificationCenter.default.addObserver(
            self, selector: #selector(visibilityChanged(_:)),
            name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        NotificationCenter.default.addObserver(
            self, selector: #selector(visibilityChanged(_:)), name: NSWindow.didChangeScreenNotification, object: panel)
        details.delegate = self
        details.behavior = .transient
        details.animates = false
        let visible = area
        let size = layoutSize
        full = CGRect(
            x: visible.maxX - size.width - 18, y: visible.maxY - size.height - 42,
            width: size.width, height: size.height)
        if let saved = settings.origin { full.origin = saved }
        let centerPoint = CGPoint(x: full.midX, y: full.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(centerPoint) }
        let restored = Edge.dock(full, in: screen?.visibleFrame ?? visible, enabled: autoHide, keeping: edge)
        settings.restoreDock(restored.edge)
        full = restored.frame
        if settings.menuOnly { hideToMenu() } else { reveal() }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self, selector: #selector(sleeping), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(waking), name: NSWorkspace.screensDidWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(waking), name: NSWorkspace.didWakeNotification, object: nil)
        sync()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        reopen()
        return true
    }
    func reopen() {
        menuController.dismissPanel()
        view.resetInteraction()
        reveal()
        bringForwardAfterMenu()
    }
    @objc private func visibilityChanged(_ note: Notification) { view.updatePlayback() }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard view.owner != nil else { return }
        menuController.dismissPanel()
        full = edge.place(full, in: area)
        if !hidden { applyFrame() }
    }
    @objc private func sleeping(_ note: Notification) {
        guard !asleep else { return }
        monitor.suspend()
        menuController.dismissPanel()
        closeDetails()
        cancelHide()
        applyFrame()
    }
    @objc private func waking(_ note: Notification) {
        guard asleep else { return }
        monitor.resume()
        scheduleHide()
    }

    private func save() {
        settings.save(origin: full.origin, hidden: hidden)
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
        autoHide && edge != .free && !hidden && !tucked && !menuController.isOpen && !details.isShown && !asleep
            && !view.dragging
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
        let warning = monitor.state.error ?? (stale ? "额度尚未更新。" : nil)
        return QuotaPanel(
            quota: quota, loading: syncing, error: warning, showsOrb: mode == .ball && !hidden,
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
        let level: NSWindow.Level = (pinned || tucked) ? .floating : .normal
        if panel.level != level { panel.level = level }
        let frame = tucked ? edge.handle(full, in: area) : full
        if !view.dragging && panel.frame != frame { panel.setFrame(frame, display: false) }
        view.refresh()
    }

    private func updateStatus() {
        status.update(
            visible: hidden || mode == .card, quota: quota, stale: stale, tip: tip,
            target: self, action: #selector(statusClick(_:)))
    }

    @objc private func statusClick(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true || !hidden {
            let click = NSEvent.mouseLocation
            let frame = button.window?.convertToScreen(button.convert(button.bounds, to: nil)) ?? .zero
            let anchor = StatusItem.menuAnchor(at: click, buttonFrame: frame, screens: NSScreen.screens.map(\.frame))
            showMenu(at: anchor)
        } else {
            toggleDetails(from: button, edge: .minY)
        }
    }

    private func showMenu(at point: CGPoint) {
        closeDetails()
        cancelHide()
        menuController.popUp(at: point)
    }

    // A level change during menu tracking can put the nonactivating panel
    // behind the previous app. Raise it once, after AppKit finishes tracking.
    private func bringForwardAfterMenu() {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.hidden, !self.asleep else { return }
            self.panel.orderFrontRegardless()
            self.view.updatePlayback()
        }
    }

    func toggleOrbDetails() {
        guard mode == .ball, !hidden, !tucked else { return }
        toggleDetails(from: view, edge: panel.frame.midX < area.midX ? .maxX : .minX)
    }

    private func toggleDetails(from anchor: NSView, edge: NSRectEdge) {
        if details.isShown {
            closeDetails()
            return
        }
        cancelHide()
        let host = CardHost(rootView: content)
        host.sizingOptions = [.preferredContentSize]
        details.contentViewController = host
        details.contentSize = host.fit()
        // Exclude the ball's transparent margin, matching the original 88 pt anchor.
        let margin = 12 * orbSize.factor
        let rect = anchor === view ? anchor.bounds.insetBy(dx: margin, dy: margin) : anchor.bounds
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
        (settings.edge, full) = Edge.dock(panel.frame, in: area, enabled: autoHide)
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
        settings.menuOnly = false
    }
    func changeMode(_ new: Layout, menuOnly: Bool = false) {
        let center = CGPoint(x: full.midX, y: full.midY)
        settings.mode = new
        let size = layoutSize
        full = edge.place(
            CGRect(
                x: center.x - size.width / 2, y: center.y - size.height / 2,
                width: size.width, height: size.height), in: area)
        if menuOnly {
            hideToMenu()
        } else {
            reveal()
            save()
        }
    }

    func previewOrbSize(_ size: OrbSize) {
        guard size != orbSize else { return }
        // Anchor the entire gesture to its starting point, even if the larger
        // frame needs to be clamped against a screen edge.
        let center = resizeCenter ?? CGPoint(x: full.midX, y: full.midY)
        resizeCenter = center
        settings.orbSize = size
        guard mode == .ball else { return }
        let screen = NSScreen.screens.first { $0.frame.contains(center) }
        full = size.frame(around: center, in: screen?.visibleFrame ?? area, edge: edge)
        guard !hidden, !tucked else { return }
        panel.setFrame(full, display: false)
        view.previewSize(size)
    }

    func finishOrbResize() {
        guard resizeCenter != nil else { return }
        resizeCenter = nil
        if mode == .ball && !hidden { applyFrame() }
        save()
    }

    func sync() { monitor.sync() }

    private func update(_ change: QuotaMonitor.Change) {
        menuController.updatePanel()
        // With an existing reading only the refresh controls need updating.
        if change == .loading && desktopCard == nil && !details.isShown { return }
        let now = Date()
        stale = monitor.state.isStale(at: now)
        tip = syncing ? "正在读取周额度" : monitor.state.error ?? "等待新周期额度"
        if let q = quota {
            tip =
                "剩余 \(WeeklyQuota.percent(q.left)) · 匀速 \(WeeklyQuota.percent(q.target(now)))\n"
                + resetFormat.string(from: q.reset) + " 重置" + (stale ? " · 缓存" : "")
        }
        updateStatus()
        if !tucked && !hidden && !asleep {
            if mode == .ball { view.refresh() } else { applyFrame() }
        }
        if details.isShown, let host = details.contentViewController as? CardHost {
            details.contentSize = host.update(content)
        }
    }

    func previewTheme(_ selected: OrbTheme?) {
        let next = showsOrb && selected != theme ? selected : nil
        guard next != hoveredTheme else { return }
        hoveredTheme = next
        view.refresh()
    }

    func selectTheme(_ selected: OrbTheme) {
        hoveredTheme = nil
        settings.theme = selected
        changeMode(.ball)
    }

    func perform(_ command: WidgetCommand) {
        switch command {
        case .visibility:
            if hidden || tucked { reveal() } else { hideToMenu() }
        case .refresh: sync()
        case .motion:
            settings.animate.toggle()
            view.refresh()
        case .docking:
            settings.autoHide.toggle()
            (settings.edge, full) = Edge.dock(full, in: area, enabled: autoHide)
            reveal()
        case .pin:
            settings.pinned.toggle()
            applyFrame()
            bringForwardAfterMenu()
        case .login: menuController.toggleLogin()
        case .quit: NSApp.terminate(nil)
        }
        save()
    }
}
