import AppKit

// The desktop panel never requires key-window status. Catch the secondary
// click before routing it to either the artwork or the embedded SwiftUI card.
@MainActor
final class WidgetPanel: NSPanel {
    var onContextMenu: ((CGPoint) -> Void)?

    override func sendEvent(_ event: NSEvent) {
        let secondary =
            event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        if secondary, let onContextMenu {
            onContextMenu(convertPoint(toScreen: event.locationInWindow))
            return
        }
        super.sendEvent(event)
    }
}
