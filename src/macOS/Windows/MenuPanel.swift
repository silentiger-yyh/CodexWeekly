import AppKit
import SwiftUI

// A short-lived, nonactivating menu. AppKit coordinates are in screen points,
// including negative origins and menu bars on a secondary display.
@MainActor
final class MenuPanel: NSPanel {
    static let size = CGSize(width: 332, height: 432)
    let anchor: CGPoint
    let model: PanelMenuModel
    private var monitors: [Any] = []

    static func placement(at point: CGPoint, in area: CGRect, beside orb: CGRect?) -> CGRect {
        let work = area.insetBy(dx: 6, dy: 6)
        let scale = min(1, work.width / size.width, work.height / size.height)
        let width = floor(size.width * scale)
        let height = floor(size.height * scale)
        var origin = CGPoint(x: point.x, y: point.y - height * 5 / 6)
        if let orb, orb.intersects(work) {
            if orb.maxX + 5 + width <= work.maxX {
                origin.x = orb.maxX + 5
            } else if orb.minX - 5 - width >= work.minX {
                origin.x = orb.minX - 5 - width
            }
        }
        let frame = CGRect(origin: origin, size: CGSize(width: width, height: height))
        return Edge.free.place(frame, in: work)
    }

    init(controller: WidgetMenu, anchor: CGPoint) {
        self.anchor = anchor
        model = PanelMenuModel(controller: controller)
        let owner = controller.owner
        let screen = NSScreen.screens.first { NSMouseInRect(anchor, $0.frame, false) } ?? owner.panel.screen
        let area = screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? CGRect(origin: .zero, size: Self.size)
        let frame = Self.placement(at: anchor, in: area, beside: owner.showsOrb ? owner.panel.frame : nil)
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        let scale = min(frame.width / Self.size.width, frame.height / Self.size.height)
        let host = NSHostingView(
            rootView: PanelMenuView(model: model).scaleEffect(scale)
                .frame(width: frame.width, height: frame.height))
        host.sizingOptions = []
        contentView = host
        setFrame(frame, display: false)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func present() {
        let mouse: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let local = NSEvent.addLocalMonitorForEvents(matching: mouse) { [weak self] event in
            if event.window !== self { self?.model.controller.dismissPanel() }
            return event
        }
        let global = NSEvent.addGlobalMonitorForEvents(matching: mouse) { [weak self] _ in
            self?.model.controller.dismissPanel()
        }
        monitors = [local, global].compactMap { $0 }
        makeKeyAndOrderFront(nil)
        // Start on the panel so disabling Refresh cannot advance focus to another button.
        makeFirstResponder(nil)
    }

    override func resignKey() {
        super.resignKey()
        if model.controller.panel === self { model.controller.dismissPanel() }
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, model.handleKey(event.keyCode) { return }
        if event.type == .leftMouseDown, firstResponder !== self { makeFirstResponder(nil) }
        super.sendEvent(event)
    }

    func dismiss() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        orderOut(nil)
        contentView = nil
    }
}
