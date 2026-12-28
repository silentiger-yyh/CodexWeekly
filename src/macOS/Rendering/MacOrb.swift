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
    private let label = CATextLayer()
    private var size = OrbSize.standard
    private var lastLabel: String?
    private(set) var running = false

    init(theme: OrbTheme = .fallback) {
        self.theme = theme
        face = theme.make()
        root.frame = CGRect(origin: .zero, size: Layout.ball.size)
        root.addSublayer(face.root)
        label.alignmentMode = .center
        label.shadowColor = rgb(0x030327).cgColor
        label.shadowOffset = .zero
        label.shadowOpacity = 0.95
        label.shadowRadius = 1.6
        // The glow stays fixed across animation frames.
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
        let baseSize: CGFloat = value.count >= 5 ? 16 : (value.count == 4 ? 19 : 23)
        var font = NSFont.monospacedDigitSystemFont(ofSize: baseSize * 1.09, weight: .semibold)
        if theme.rounded, let rounded = font.fontDescriptor.withDesign(.rounded) {
            font = NSFont(descriptor: rounded, size: min(21, baseSize)) ?? font
        }
        let text = NSMutableAttributedString(string: value, attributes: [.font: font, .foregroundColor: NSColor.white])
        if value.hasSuffix("%") {
            text.addAttribute(.font, value: NSFont.systemFont(ofSize: 13, weight: .semibold),
                              range: NSRange(location: text.length-1, length: 1))
            text.addAttribute(.baselineOffset, value: 1.0, range: NSRange(location: text.length-1, length: 1))
            // Keep long readings within the clear part of the lens at full digit size.
            let excess = text.size().width - 48
            if excess > 0 {
                let digits = NSRange(location: 0, length: text.length - 1)
                text.addAttribute(.kern, value: -excess / CGFloat(digits.length), range: digits)
            }
        }
        let height = ceil(text.size().height)
        label.frame = CGRect(x: 21, y: 56-height/2 + (face.showingPace ? 5 : 0), width: 70, height: height+1)
        label.string = text
    }

    func setRunning(_ value: Bool) {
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
