import AppKit

@MainActor
final class StatusItem {
    private var status: NSStatusItem?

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
