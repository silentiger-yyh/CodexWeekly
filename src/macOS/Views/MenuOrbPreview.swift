import AppKit

// A menu-hosted face for card, menu-bar and constrained desktop layouts.
// It shares the current reading and never creates another desktop window.
@MainActor
final class MenuOrbPreview: NSView {
    private(set) var orb: MacOrb?
    private let size: OrbSize

    init(size: OrbSize = .standard) {
        self.size = size
        let canvas = size == .standard ? CGSize(width: 124, height: 96) : size.canvas
        super.init(frame: CGRect(origin: .zero, size: canvas))
        wantsLayer = true
        setAccessibilityLabel("悬浮球主题预览")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ theme: OrbTheme, owner: MacWidget, animated: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if orb?.theme != theme {
            let previous = orb
            clear()
            let art = MacOrb(theme: theme, replacing: previous)
            art.resize(to: size)
            // SwiftUI may attach the live header before its final size is known.
            art.root.autoresizingMask = [.layerMinXMargin, .layerMaxXMargin, .layerMinYMargin, .layerMaxYMargin]
            art.root.position = CGPoint(x: bounds.midX, y: bounds.midY)
            layer?.addSublayer(art.root)
            orb = art
        }
        orb?.show(owner.quota, now: Date(), scale: window?.backingScaleFactor ?? 2)
        orb?.setRunning(animated && owner.animate && owner.quota != nil && !owner.asleep, screen: window?.screen)
    }

    func clear() {
        orb?.setRunning(false)
        orb?.root.removeFromSuperlayer()
        orb = nil
    }
}
