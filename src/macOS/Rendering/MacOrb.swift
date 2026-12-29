import AppKit
import QuartzCore

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

// A face owns its artwork and any animation resources. The window only
// talks to MacOrb and never needs to know which renderer is in use.
@MainActor
protocol OrbFace: AnyObject {
    var root: CALayer { get }
    var showingPace: Bool { get }
    func show(_ quota: WeeklyQuota?, now: Date, scale: CGFloat)
    func hover(_ point: CGPoint?)
    func setRunning(_ running: Bool)
}

@MainActor
final class MacOrb {
    let root = CALayer()
    let theme: OrbTheme
    private let face: any OrbFace
    static let center = CGPoint(x: 56, y: 56)
    static let radius: CGFloat = 33.5
    static func point(_ percent: Double) -> CGPoint {
        let angle = CGFloat(percent) * .pi / 50
        return CGPoint(x: 56 + radius * sin(angle), y: 56 + radius * cos(angle))
    }
    private let label = OrbReadout()
    private var size = OrbSize.standard
    private var lastLabel: String?
    private(set) var running = false

    init(theme: OrbTheme = .fallback, face injectedFace: (any OrbFace)? = nil, replacing previous: MacOrb? = nil) {
        self.theme = theme
        if let injectedFace {
            face = injectedFace
        } else if MaterialRenderer.device != nil {
            face = MaterialFace(theme: theme, replacing: previous?.face as? MaterialFace)
        } else {
            face = theme.make()
        }
        root.frame = CGRect(origin: .zero, size: Layout.ball.size)
        root.addSublayer(face.root)
        label.shouldRasterize = true
        root.addSublayer(label)
    }

    // During a drag, reuse all live layers. Refresh pixel density only when
    // the gesture ends, so the water renderer is not rebuilt on every tick.
    func resize(to newSize: OrbSize) {
        guard size != newSize else { return }
        hover(nil)
        size = newSize
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let side = size.canvas.width
        root.position = CGPoint(x: side / 2, y: side / 2)
        root.setAffineTransform(CGAffineTransform(scaleX: size.factor, y: size.factor))
        CATransaction.commit()
    }

    func show(_ q: WeeklyQuota?, now: Date, scale displayScale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let scale = max(1, displayScale * size.factor)
        let wasShowing = face.showingPace
        face.show(q, now: now, scale: scale)
        let value = q.map { WeeklyQuota.percent($0.left) } ?? "–"
        guard value != lastLabel || label.contentsScale != scale || wasShowing != face.showingPace else { return }
        lastLabel = value
        root.contentsScale = scale
        label.contentsScale = scale
        label.rasterizationScale = scale
        label.frame = CGRect(x: 21, y: face.showingPace ? 45 : 40, width: 70, height: 32)
        label.string = value
        label.setNeedsDisplay()
    }

    func setRunning(_ value: Bool, screen: NSScreen? = nil) {
        if value { (face as? MaterialFace)?.follow(screen) }
        guard running != value else { return }
        running = value
        face.setRunning(value)
        if !value { hover(nil) }
    }

    func hover(_ point: CGPoint?) {
        let wasShowing = face.showingPace
        face.hover(point.map { CGPoint(x: $0.x / size.factor, y: $0.y / size.factor) })
        guard wasShowing != face.showingPace else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        label.position.y += face.showingPace ? 5 : -5
        CATransaction.commit()
    }
}
