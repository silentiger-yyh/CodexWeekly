import AppKit

@MainActor
private final class SizeSlider: NSSlider {
    var onFinish: (() -> Void)?
    private(set) var tracking = false

    override func mouseDown(with event: NSEvent) {
        guard let window, let cell = cell as? NSSliderCell else { return }
        // Track in the menu's event loop. Keep the grip offset when the user
        // grabs the thumb, and jump directly to the value on a track click.
        let thumb = cell.knobRect(flipped: isFlipped)
        let start = convert(event.locationInWindow, from: nil)
        let rail = cell.barRect(flipped: isFlipped).insetBy(dx: thumb.width / 2, dy: 0)
        guard rail.width > 0 else { return }
        let initialX = rail.minX + rail.width * (doubleValue - minValue) / (maxValue - minValue)
        let offset = thumb.contains(start) ? start.x - initialX : 0
        tracking = true
        defer {
            tracking = false
            onFinish?()
        }
        func update(_ event: NSEvent) {
            let x = convert(event.locationInWindow, from: nil).x - offset
            let fraction = min(1, max(0, (x - rail.minX) / rail.width))
            let next = (minValue + fraction * (maxValue - minValue)).rounded()
            guard doubleValue != next else { return }
            doubleValue = next
            sendAction(action, to: target)
        }
        if !thumb.contains(start) { update(event) }
        while window.isVisible {
            if let next = window.nextEvent(
                matching: [.leftMouseDragged, .leftMouseUp], until: Date(timeIntervalSinceNow: 0.1),
                inMode: .eventTracking, dequeue: true)
            {
                update(next)
                if next.type == .leftMouseUp { break }
            } else if NSEvent.pressedMouseButtons & 1 == 0 {
                break
            }
        }
    }
}

@MainActor
final class OrbSizeControl: NSView {
    private let slider = SizeSlider()
    private let value = NSButton()
    private weak var owner: MacWidget?

    init(owner: MacWidget) {
        self.owner = owner
        super.init(frame: CGRect(x: 0, y: 0, width: 210, height: 48))
        let label = NSTextField(labelWithString: "悬浮球大小")
        label.font = .menuFont(ofSize: 0)
        // Match the native menu's 24 pt rows. The label adds a 2 pt inset
        // before its glyphs, while the slider track starts at its frame.
        let textColumn: CGFloat = 30
        let rightColumn: CGFloat = 204
        label.frame = CGRect(x: textColumn - 2, y: 28, width: 114, height: 16)
        addSubview(label)

        value.isBordered = false
        value.alignment = .right
        value.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        value.toolTip = "恢复到 100%"
        value.setAccessibilityLabel("恢复悬浮球原始大小")
        value.frame = CGRect(x: rightColumn - 56, y: 26, width: 56, height: 20)
        value.autoresizingMask = .minXMargin
        value.target = self
        value.action = #selector(resetSize)
        addSubview(value)

        slider.minValue = Double(OrbSize.range.lowerBound)
        slider.maxValue = Double(OrbSize.range.upperBound)
        slider.isContinuous = true
        slider.frame = CGRect(x: textColumn, y: 3, width: rightColumn - textColumn, height: 21)
        slider.autoresizingMask = .width
        slider.setAccessibilityLabel("悬浮球大小")
        slider.target = self
        slider.action = #selector(adjustSize)
        slider.onFinish = { [weak owner] in owner?.finishOrbResize() }
        addSubview(slider)
        slider.doubleValue = Double(owner.orbSize.percent)
        display(owner.orbSize)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func display(_ size: OrbSize) {
        let text = "\(size.percent)%"
        value.title = text
        value.contentTintColor = size == .standard ? .secondaryLabelColor : .controlAccentColor
        slider.setAccessibilityValueDescription(text)
    }

    @objc private func adjustSize() {
        let size = OrbSize(Int(slider.doubleValue.rounded()))
        display(size)
        owner?.previewOrbSize(size)
        if !slider.tracking { owner?.finishOrbResize() }
    }

    @objc private func resetSize() {
        slider.doubleValue = Double(OrbSize.standard.percent)
        adjustSize()
    }
}
