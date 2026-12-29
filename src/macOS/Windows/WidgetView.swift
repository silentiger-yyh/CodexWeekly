import AppKit
import QuartzCore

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
        let area = NSTrackingArea(
            rect: bounds,
            options: [
                .mouseEnteredAndExited, .mouseMoved,
                .activeAlways, .inVisibleRect,
            ], owner: self, userInfo: nil)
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
        if owner.tucked {
            owner.reveal()
            return
        }
        if event.clickCount == 2 {
            owner.changeMode(owner.mode.next)
            return
        }
        down = NSEvent.mouseLocation
        anchor = owner.panel.frame.origin
        moved = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = down else { return }
        let p = NSEvent.mouseLocation
        let dx = p.x - start.x, dy = p.y - start.y
        if abs(dx) + abs(dy) < 3 && !moved { return }
        if !moved { owner?.closeDetails() }
        moved = true
        owner?.move(to: CGPoint(x: anchor.x + dx, y: anchor.y + dy), pointer: p)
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
    func resetInteraction() {
        down = nil
        moved = false
        slideID += 1
        layer?.removeAnimation(forKey: "edgeSlide")
        orb?.hover(nil)
    }
    func previewSize(_ size: OrbSize) {
        orb?.resize(to: size)
    }
    func refresh() {
        guard let owner = owner else { return }
        let ball = owner.showsOrb
        let theme = owner.displayedTheme
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Keep the paused scene across a short edge slide, but don't retain
        // its textures or native pixel buffers in card or menu-bar mode.
        let previous = orb
        if let old = previous, old.theme != theme || owner.mode != .ball || owner.hidden {
            old.setRunning(false)
            old.root.removeFromSuperlayer()
            orb = nil
        }
        if ball && orb == nil {
            let art = MacOrb(theme: theme, replacing: previous)
            layer?.addSublayer(art.root)
            orb = art
        }
        orb?.root.isHidden = !ball
        if ball && !owner.asleep {
            orb?.resize(to: owner.orbSize)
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
        let visible = owner.showsOrb && owner.panel.occlusionState.contains(.visible)
        orb.setRunning(visible && owner.animate && owner.quota != nil && !owner.asleep, screen: window?.screen)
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
        motion.timingFunction =
            hiding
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
