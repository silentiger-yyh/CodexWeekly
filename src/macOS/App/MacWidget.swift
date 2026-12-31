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
    private let displays: @MainActor () -> [WidgetDisplay]
    private var currentDisplay: WidgetDisplay?
    private var pendingRestore: DispatchWorkItem?
    private var full = CGRect.zero
    private var resizeCenter: CGPoint?
    private var hideTimer: Timer?
    private var slidingOut = false
    private(set) var tucked = false
    private(set) var hidden = false
    private(set) var tip = ""
    private var stale = false

    init(
        defaults: UserDefaults = .standard,
        displays: @escaping @MainActor () -> [WidgetDisplay] = { WidgetDisplay.connected() }
    ) {
        settings = WidgetSettings(defaults: defaults)
        self.displays = displays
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
        currentDisplay?.work ?? panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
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
        NotificationCenter.default.addObserver(
            self, selector: #selector(panelMoved(_:)), name: NSWindow.didMoveNotification, object: panel)
        details.delegate = self
        details.behavior = .transient
        details.animates = false
        full.size = layoutSize
        resolveDisplay()
        if settings.menuOnly { hideToMenu() } else { reveal() }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self, selector: #selector(sleeping), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(waking), name: NSWorkspace.screensDidWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(waking), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(
            self, selector: #selector(waking), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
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
    // NSWindow.screen may already point at the laptop when AppKit announces a
    // display change. Always resolve from the last user placement, never from that window.
    @discardableResult
    private func resolveDisplay() -> Bool {
        let screens = displays()
        guard let primary = screens.first else { return false }
        let size = full.isEmpty ? layoutSize : full.size
        if let saved = settings.placement {
            let target = screens.first { $0.id == saved.id } ?? primary
            currentDisplay = target
            full = saved.frame(on: target, size: size, mode: mode, edge: edge)
        } else {
            // Upgrade the old global origin only once its screen is actually present.
            let origin =
                settings.origin
                ?? CGPoint(
                    x: primary.work.maxX - size.width - 18, y: primary.work.maxY - size.height - 42)
            let box = CGRect(origin: origin, size: size)
            let center = CGPoint(x: box.midX, y: box.midY)
            let match = screens.first { $0.frame.contains(center) }
            currentDisplay = match ?? primary
            if let match {
                let restored = Edge.dock(box, in: match.work, enabled: autoHide, keeping: edge)
                settings.restoreDock(restored.edge)
                full = restored.frame
                settings.savePlacement(full, on: match)
            } else {
                full = edge.place(box, in: primary.work)
            }
        }
        return true
    }

    func restoreWindowPosition() {
        guard !asleep, !view.dragging, resizeCenter == nil, resolveDisplay() else { return }
        if !hidden { applyFrame() }
    }

    // AppKit may move the panel after the wake callback. Coalesce notifications
    // for that transition. A display that reconnects much later triggers its own pass.
    private func scheduleRestore() {
        guard !asleep, !view.dragging, resizeCenter == nil else { return }
        pendingRestore?.cancel()
        let task = DispatchWorkItem { [weak self] in
            self?.pendingRestore = nil
            self?.restoreWindowPosition()
        }
        pendingRestore = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: task)
    }

    @objc private func visibilityChanged(_ note: Notification) {
        view.updatePlayback()
        if note.name == NSWindow.didChangeScreenNotification || panel.occlusionState.contains(.visible) {
            scheduleRestore()
        }
    }

    @objc private func panelMoved(_ note: Notification) {
        guard !hidden, !full.isEmpty else { return }
        if panel.frame.origin != panelTarget.origin { scheduleRestore() }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard !full.isEmpty else { return }
        menuController.dismissPanel()
        scheduleRestore()
    }
    @objc func sleeping(_ note: Notification) {
        guard !asleep else { return }
        monitor.suspend()
        pendingRestore?.cancel()
        pendingRestore = nil
        slidingOut = false
        view.resetInteraction()
        menuController.dismissPanel()
        closeDetails()
        cancelHide()
        applyFrame()
    }
    @objc func waking(_ note: Notification) {
        if asleep {
            resolveDisplay()
            monitor.resume()
            if !hidden { applyFrame() }
            scheduleHide()
        }
        scheduleRestore()
    }

    private func save() {
        settings.save(hidden: hidden)
    }

    private func rememberLayout() {
        guard let currentDisplay, currentDisplay.id == settings.placement?.id else { return }
        settings.savePlacement(full, on: currentDisplay)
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

    private var panelTarget: CGRect {
        if tucked { return edge.handle(full, in: area) }
        // NSPanel floors its origin even on Retina. Keep the precise center in
        // full so resizing to an odd size and back cannot move the saved anchor.
        return CGRect(origin: CGPoint(x: floor(full.minX), y: floor(full.minY)), size: full.size)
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
                full = edge.place(proposed, in: area)
            }
        } else {
            // Removing the host also stops the one-second countdown.
            desktopCard?.removeFromSuperview()
            desktopCard = nil
        }
        panel.hasShadow = onDesktop
        let level: NSWindow.Level = (pinned || tucked) ? .floating : .normal
        if panel.level != level { panel.level = level }
        let frame = panelTarget
        if !asleep && !view.dragging && panel.frame != frame { panel.setFrame(frame, display: false) }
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
        let center = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        guard let target = displays().first(where: { $0.frame.contains(center) }) else {
            scheduleRestore()
            return
        }
        currentDisplay = target
        (settings.edge, full) = Edge.dock(panel.frame, in: target.work, enabled: autoHide)
        applyFrame()
        settings.savePlacement(full, on: target)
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
        let changingLayout = mode != new
        settings.mode = new
        let size = layoutSize
        full = edge.place(
            CGRect(
                x: center.x - size.width / 2, y: center.y - size.height / 2,
                width: size.width, height: size.height), in: area)
        if changingLayout { rememberLayout() }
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
        full = size.frame(around: center, in: area, edge: edge)
        guard !hidden, !tucked else { return }
        panel.setFrame(panelTarget, display: false)
        view.previewSize(size)
    }

    func finishOrbResize() {
        guard resizeCenter != nil else { return }
        resizeCenter = nil
        if mode == .ball {
            if !hidden { applyFrame() }
            rememberLayout()
        }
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
            rememberLayout()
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
