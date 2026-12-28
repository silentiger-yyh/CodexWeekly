import AppKit

@MainActor
final class StatusItem {
    private var status: NSStatusItem?

    // A mirrored menu bar can report the button window on the previously active display.
    // Keep all coordinates in AppKit screen points, including the menu bar itself.
    static func menuAnchor(at click: CGPoint, buttonFrame: CGRect, screens: [CGRect]) -> CGPoint {
        if NSMouseInRect(click, buttonFrame, false) {
            return CGPoint(x: buttonFrame.minX, y: buttonFrame.minY)
        }
        guard let display = screens.first(where: { NSMouseInRect(click, $0, false) }) else { return click }
        return CGPoint(
            x: max(display.minX, click.x - buttonFrame.width / 2),
            y: min(click.y, display.maxY - buttonFrame.height))
    }

    func update(
        visible: Bool, quota: WeeklyQuota?, stale: Bool, tip: String,
        target: AnyObject, action: Selector
    ) {
        guard visible else {
            status?.isVisible = false
            return
        }
        if status == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            if let button = item.button {
                button.image = NSImage(
                    systemSymbolName: "gauge.with.dots.needle.50percent", accessibilityDescription: nil)
                button.image?.isTemplate = true
                button.imagePosition = .imageLeading
                button.target = target
                button.action = action
                button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            }
            status = item
        }
        status?.isVisible = true
        guard let button = status?.button else { return }
        let value = quota.map { WeeklyQuota.percent($0.left) } ?? "—"
        let title = " " + value + (stale ? " !" : "")
        if button.title != title {
            button.attributedTitle = NSAttributedString(
                string: title,
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)])
        }
        guard button.toolTip != tip else { return }
        button.toolTip = tip
        button.setAccessibilityLabel("Codex 额度 · " + tip)
    }
}
