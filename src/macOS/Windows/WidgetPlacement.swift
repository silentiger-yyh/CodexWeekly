import AppKit
import ColorSync

// NSScreen objects, display numbers and desktop coordinates can change during wake.
struct WidgetDisplay: Equatable {
    let id: String
    let frame: CGRect
    let work: CGRect

    @MainActor
    static func connected() -> [Self] {
        NSScreen.screens.compactMap { screen in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let number = screen.deviceDescription[key] as? NSNumber,
                let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value),
                !screen.frame.isEmpty, !screen.visibleFrame.isEmpty
            else { return nil }
            return Self(
                id: CFUUIDCreateString(nil, uuid.takeRetainedValue()) as String,
                frame: screen.frame, work: screen.visibleFrame)
        }
    }
}

// Keep the user's choice independent of the temporary frame AppKit gives the panel.
// Measure against the whole display so a transient Dock or menu bar only clips the
// result, never the saved position. A card grows down from its normal top edge.
struct WidgetPlacement: Equatable {
    let id: String
    let center: CGPoint

    init?(id: String, center: CGPoint) {
        guard !id.isEmpty, (0...1).contains(center.x), (0...1).contains(center.y) else { return nil }
        self.id = id
        self.center = center
    }

    init(frame: CGRect, on display: WidgetDisplay, mode: Layout) {
        id = display.id
        let y = mode == .card ? frame.maxY - mode.size.height / 2 : frame.midY
        center = CGPoint(
            x: (frame.midX - display.frame.minX) / display.frame.width,
            y: (y - display.frame.minY) / display.frame.height)
    }

    func frame(on display: WidgetDisplay, size: CGSize, mode: Layout, edge: Edge) -> CGRect {
        let bounds = display.frame
        let x = bounds.minX + center.x * bounds.width
        let y = bounds.minY + center.y * bounds.height
        let top = y + (mode == .card ? mode.size.height : size.height) / 2
        // Preserve half-point positions on Retina without accumulating rounding error.
        let point = CGPoint(x: ((x - size.width / 2) * 2).rounded() / 2, y: ((top - size.height) * 2).rounded() / 2)
        return edge.place(CGRect(origin: point, size: size), in: display.work)
    }
}
