import AppKit
import QuartzCore
import SwiftUI

enum OrbTheme: String, CaseIterable {
    case neon, aurora, solar

    init(saved: String?) { self = saved.flatMap(Self.init(rawValue:)) ?? .neon }

    var title: String {
        switch self {
        case .neon: return "霓虹水球"
        case .aurora: return "极光星轨"
        case .solar: return "日冕流金"
        }
    }

    var icon: NSImage? {
        let symbol: String, tint: Int
        switch self {
        case .neon: (symbol, tint) = ("drop.fill", 0x598dff)
        case .aurora: (symbol, tint) = ("sparkles", 0x29c9af)
        case .solar: (symbol, tint) = ("sun.max.fill", 0xf69c30)
        }
        return NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(paletteColors: [rgb(tint)]))
    }
}

// Both layered themes use the system compositor. The quota, clock marker and
// readout remain stationary and never participate in the orbital animation.
@MainActor
final class OrbScene {
    let root = CALayer()
    private let drawing: OrbDrawing
    private let motion = CALayer()
    private let meter = CALayer()
    private let tip = CALayer()
    private let marker = CALayer()
    private let hint = CATextLayer()
    private var remaining: Double?
    var showingPace: Bool { !hint.isHidden }

    init(theme: OrbTheme) {
        drawing = OrbDrawing(solar: theme == .solar)
        root.frame = CGRect(origin: .zero, size: Layout.ball.size)
        root.contents = drawing.image(drawing.drawShell)
        motion.frame = root.bounds
        motion.speed = 0
        root.addSublayer(motion)
        if theme == .solar {
            let inner = root.bounds.insetBy(dx: 25, dy: 25)
            spin(in: inner, seconds: 16, draw: drawing.drawCorona)
            spin(in: inner, seconds: 11, clockwise: false, draw: drawing.drawEmbers)
            spin(in: root.bounds, seconds: 9, draw: drawing.drawSunrise)
        } else {
            addAurora()
        }
        meter.frame = root.bounds
        root.addSublayer(meter)
        marker.bounds = CGRect(x: 0, y: 0, width: 5.5, height: 5.5)
        marker.cornerRadius = 2.75
        marker.backgroundColor = rgb(0xffab14).cgColor
        marker.borderColor = NSColor.white.cgColor
        marker.borderWidth = 0.9
        marker.shadowColor = NSColor.black.cgColor
        marker.shadowOpacity = 0.9
        marker.shadowRadius = 1
        marker.shadowOffset = .zero
        root.addSublayer(marker)
        // A white center leaves a gold rim when both readings coincide.
        tip.bounds = CGRect(x: 0, y: 0, width: 3.2, height: 3.2)
        tip.cornerRadius = 1.6
        tip.backgroundColor = NSColor.white.cgColor
        root.addSublayer(tip)
        hint.frame = CGRect(x: 30, y: 38, width: 52, height: 12)
        hint.alignmentMode = .center
        hint.isHidden = true
        root.addSublayer(hint)
    }

    private func addAurora() {
        // Keep the rotating textures tight around their visible pixels.
        let interior = motion.bounds.insetBy(dx: 25, dy: 25)
        spin(in: interior, seconds: 8, draw: drawing.drawGlow)
        spin(in: interior, seconds: 12, clockwise: false) { [drawing] in drawing.drawRibbon(in: &$0, shift: 0) }
        spin(in: interior, seconds: 16) { [drawing] in drawing.drawRibbon(in: &$0, shift: .pi) }
        // Both heads and tails share one rigid orbit and a single linear clock.
        let orbit = spin(in: motion.bounds, seconds: 4, draw: drawing.drawOrbit)
        let starBounds = motion.bounds.insetBy(dx: 51, dy: 51)
        let sparkle = drawing.image(in: starBounds, drawing.drawSparkle)
        for x in [-OrbDrawing.orbitRadius, OrbDrawing.orbitRadius] {
            let star = CALayer()
            star.frame = starBounds.offsetBy(dx: x, dy: 0)
            star.contents = sparkle
            orbit.addSublayer(star)
            rotate(star, seconds: 8, clockwise: false)
            let pulse = CABasicAnimation(keyPath: "transform.scale")
            pulse.fromValue = 0.76
            pulse.toValue = 1.24
            pulse.duration = 1
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            star.add(pulse, forKey: "pulse")
        }
        spin(in: motion.bounds, seconds: 8, clockwise: false, draw: drawing.drawParticles)
    }

    func show(_ quota: WeeklyQuota?, now: Date, scale: CGFloat) {
        if meter.contents == nil || remaining != quota?.left {
            remaining = quota?.left
            meter.contents = drawing.image { [drawing, remaining] in
                drawing.drawMeter(in: &$0, remaining: remaining)
            }
        }
        marker.contentsScale = scale
        tip.contentsScale = scale
        tip.isHidden = (quota?.left ?? 0) <= 0
        if let quota { tip.position = MacOrb.point(quota.left) }
        marker.isHidden = quota == nil
        guard let pace = quota?.target(now) else { hover(nil); return }
        marker.position = MacOrb.point(pace)
        hint.contentsScale = scale
        hint.string = NSAttributedString(string: "应剩 " + WeeklyQuota.percent(pace), attributes: [
            .foregroundColor: NSColor.white, .font: NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)
        ])
    }

    func hover(_ point: CGPoint?) {
        let near = !marker.isHidden && (point.map {
            abs($0.x - marker.position.x) <= 9.5 && abs($0.y - marker.position.y) <= 9.5
        } ?? false)
        guard near != showingPace else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hint.isHidden = !near
        marker.setAffineTransform(near ? CGAffineTransform(scaleX: 1.15, y: 1.15) : .identity)
        CATransaction.commit()
    }

    // Only this subtree stops. A resumed animation keeps its angle even when
    // the app spent hours hidden, docked or asleep.
    func setRunning(_ running: Bool) {
        guard running != (motion.speed != 0) else { return }
        let now = CACurrentMediaTime()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if running {
            motion.beginTime = now - motion.timeOffset
            motion.timeOffset = 0
            motion.speed = 1
        } else {
            let offset = motion.convertTime(now, from: nil)
            motion.speed = 0
            motion.timeOffset = offset
        }
        CATransaction.commit()
    }

    @discardableResult
    private func spin(in frame: CGRect, seconds: Double, clockwise: Bool = true,
                      draw: @escaping (inout GraphicsContext) -> Void) -> CALayer {
        let layer = CALayer()
        layer.frame = frame
        layer.contents = drawing.image(in: frame, draw)
        layer.minificationFilter = .trilinear
        motion.addSublayer(layer)
        rotate(layer, seconds: seconds, clockwise: clockwise)
        return layer
    }

    private func rotate(_ layer: CALayer, seconds: Double, clockwise: Bool) {
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = 0.0
        // The AppKit view uses an upward-positive Y axis.
        turn.toValue = clockwise ? -2 * Double.pi : 2 * Double.pi
        turn.duration = seconds
        turn.timingFunction = CAMediaTimingFunction(name: .linear)
        turn.repeatCount = .infinity
        layer.add(turn, forKey: "turn")
    }

}

// Render each small texture once. There is no per-frame Canvas, timer or image sequence.
private struct OrbDrawing {
    let solar: Bool
    static let side: CGFloat = 112
    static let orbitRadius: CGFloat = 39.5
    private let center = CGPoint(x: side / 2, y: side / 2)
    private let meterRadius: Double = 33.5
    private let mint = Color(red: 0.25, green: 1, blue: 0.86)
    private let azure = Color(red: 0.10, green: 0.63, blue: 1)
    private let violet = Color(red: 0.62, green: 0.36, blue: 1)

    @MainActor
    func image(in frame: CGRect = CGRect(x: 0, y: 0, width: side, height: side),
               _ draw: @escaping (inout GraphicsContext) -> Void) -> CGImage? {
        let renderer = ImageRenderer(content: Canvas { context, _ in
            context.translateBy(x: -frame.minX, y: -frame.minY)
            draw(&context)
        }.frame(width: frame.width, height: frame.height))
        renderer.scale = 3
        return renderer.cgImage
    }

    private func point(radius: Double, angle: Double) -> CGPoint {
        CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    private func meterAngle(_ fraction: Double) -> Double {
        -.pi / 2 + 2 * .pi * fraction
    }

    private func disk(at point: CGPoint, radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                               width: radius * 2, height: radius * 2))
    }

    private func glow(in context: inout GraphicsContext, at point: CGPoint, radius: Double, color: Color) {
        context.fill(disk(at: point, radius: radius),
                     with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                                           center: point, startRadius: 0, endRadius: radius))
    }

    func drawShell(in context: inout GraphicsContext) {
        if solar { drawSolarShell(in: &context); return }
        let shell = disk(at: center, radius: 36.5)
        context.fill(disk(at: center, radius: 46),
                     with: .radialGradient(Gradient(colors: [.black.opacity(0.44), azure.opacity(0.18), .clear]),
                                           center: center, startRadius: 34, endRadius: 46))
        context.fill(shell, with: .radialGradient(
            Gradient(colors: [Color(red: 0.025, green: 0.04, blue: 0.12),
                              Color(red: 0.04, green: 0.09, blue: 0.20),
                              Color(red: 0.09, green: 0.20, blue: 0.32)]),
            center: center, startRadius: 8, endRadius: 36.5))
        context.stroke(shell, with: .color(.white.opacity(0.32)), lineWidth: 0.7)
    }

    func drawGlow(in context: inout GraphicsContext) {
        context.clip(to: disk(at: center, radius: 30))
        glow(in: &context, at: point(radius: 29, angle: 0), radius: 21, color: mint.opacity(0.56))
        glow(in: &context, at: point(radius: 29, angle: .pi), radius: 24, color: violet.opacity(0.7))
    }

    func drawRibbon(in context: inout GraphicsContext, shift: Double) {
        context.clip(to: disk(at: center, radius: 30))
        context.blendMode = .plusLighter
        var contour = Path()
        for step in 0..<96 {
            let angle = Double(step) * .pi / 48
            let wave = 3 * sin(3 * angle + shift) + 2 * cos(2 * angle + shift)
            let vertex = point(radius: 26 + wave, angle: angle)
            if step == 0 { contour.move(to: vertex) } else { contour.addLine(to: vertex) }
        }
        contour.closeSubpath()
        let ribbon = GraphicsContext.Shading.conicGradient(
            Gradient(colors: [mint, azure.opacity(0.1), violet, azure.opacity(0.1), mint]),
            center: center, angle: .radians(shift))
        context.opacity = 0.12
        context.stroke(contour, with: ribbon, lineWidth: 6)
        context.opacity = 0.28
        context.stroke(contour, with: ribbon, lineWidth: 2.5)
        context.opacity = 0.85
        context.stroke(contour, with: ribbon, lineWidth: 0.8)
    }

    func drawMeter(in context: inout GraphicsContext, remaining: Double?) {
        context.stroke(disk(at: center, radius: meterRadius), with: .color(.white.opacity(0.14)), lineWidth: WEEKLY_TRACK_WIDTH)
        guard let remaining, remaining > 0 else { return }
        let end = meterAngle(remaining / 100)
        let normal = solar ? [sunlight, amber, ember, sunlight] : [mint, azure, violet, mint]
        let colors: [Color] = remaining <= 25 ? [.orange, .pink, .red, .orange] : normal
        var arc = Path()
        arc.addArc(center: center, radius: meterRadius, startAngle: .degrees(-90), endAngle: .radians(end), clockwise: false)
        context.stroke(arc, with: .conicGradient(Gradient(colors: colors), center: center, angle: .degrees(-90)),
                       style: StrokeStyle(lineWidth: WEEKLY_RING_WIDTH, lineCap: .round))
        let tip = point(radius: meterRadius, angle: end)
        glow(in: &context, at: tip, radius: 6, color: .white.opacity(0.7))
    }

    func drawOrbit(in context: inout GraphicsContext) {
        let radius = Self.orbitRadius
        for index in 0..<2 {
            let color = index == 0 ? mint : violet
            let angle = Double(index) * .pi
            let head = point(radius: radius, angle: angle)
            var tail = Path()
            tail.addArc(center: center, radius: radius, startAngle: .radians(angle - 1.35),
                        endAngle: .radians(angle), clockwise: false)
            context.stroke(tail, with: .linearGradient(Gradient(colors: [color.opacity(0), color]),
                                                       startPoint: point(radius: radius, angle: angle - 1.35),
                                                       endPoint: head), lineWidth: 1.2)
            glow(in: &context, at: head, radius: 5, color: color.opacity(0.9))
        }
    }

    func drawSparkle(in context: inout GraphicsContext) {
        var rays = Path()
        for step in 0..<8 {
            let vertex = point(radius: step.isMultiple(of: 2) ? 3.8 : 1.1, angle: Double(step) * .pi / 4)
            if step == 0 { rays.move(to: vertex) } else { rays.addLine(to: vertex) }
        }
        rays.closeSubpath()
        context.fill(rays, with: .color(.white.opacity(0.94)))
        context.fill(disk(at: center, radius: 1.35), with: .color(.white))
    }

    func drawParticles(in context: inout GraphicsContext) {
        for index in 0..<8 {
            let angle = Double(index) * 2.4
            let radius = Self.orbitRadius + 2.5 * sin(angle * 3)
            let size = 0.75 + 0.35 * sin(Double(index))
            context.fill(disk(at: point(radius: radius, angle: angle), radius: size),
                         with: .color(index.isMultiple(of: 2) ? mint : azure))
        }
    }
    // The solar dial has a fixed chapter ring, a pair of moving filaments
    // under the scale, and a single bead of light sweeping the outer ticks.
    private let sunlight = Color(nsColor: rgb(0xffecad))
    private let amber = Color(nsColor: rgb(0xffae3a))
    private let ember = Color(nsColor: rgb(0xf25527))

    func drawSolarShell(in context: inout GraphicsContext) {
        glow(in: &context, at: center, radius: 53, color: ember.opacity(0.65))
        let colors = [0x100d17, 0x291321, 0x651f12, 0x31171a, 0x170f16].map { Color(nsColor: rgb($0)) }
        context.fill(disk(at: center, radius: 42),
                     with: .radialGradient(Gradient(colors: colors), center: center, startRadius: 13, endRadius: 42))
        context.stroke(disk(at: center, radius: 42), with: .color(amber.opacity(0.45)), lineWidth: 0.6)
        for index in 0..<60 {
            let angle = Double(index) * .pi / 30
            let major = index.isMultiple(of: 5)
            var tick = Path()
            tick.move(to: point(radius: major ? 37 : 38.8, angle: angle))
            tick.addLine(to: point(radius: 40.6, angle: angle))
            context.stroke(tick, with: .color(sunlight.opacity(major ? 0.9 : 0.42)), lineWidth: major ? 1.2 : 0.65)
        }
    }

    func drawCorona(in context: inout GraphicsContext) {
        let gradient = GraphicsContext.Shading.conicGradient(
            Gradient(colors: [sunlight, ember.opacity(0.25), amber, ember, sunlight]), center: center)
        for i in 0..<5 {
            var path = Path()
            for j in 0..<160 {
                let a = Double(j) * .pi / 80
                let radius = 26.6 + 2.4 * sin(3*a + Double(i)*0.42) + 0.75 * cos(9*a - Double(i)*0.65)
                let p = point(radius: radius, angle: a)
                if j == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            context.opacity = i == 2 ? 0.95 : 0.36
            context.stroke(path, with: gradient, lineWidth: 0.75)
        }
    }

    func drawEmbers(in context: inout GraphicsContext) {
        for i in 0..<15 {
            let p = point(radius: 26 + 3 * sin(Double(i)*1.8), angle: Double(i)*2.4)
            glow(in: &context, at: p, radius: 4, color: amber.opacity(0.54))
            context.fill(disk(at: p, radius: i.isMultiple(of: 3) ? 0.9 : 0.45), with: .color(sunlight))
        }
    }

    func drawSunrise(in context: inout GraphicsContext) {
        let head = point(radius: 42, angle: 0)
        var arc = Path()
        arc.addArc(center: center, radius: 42, startAngle: .radians(-1.6), endAngle: .zero, clockwise: false)
        context.stroke(arc, with: .linearGradient(Gradient(colors: [.clear, amber, sunlight]),
            startPoint: point(radius: 42, angle: -1.6), endPoint: head), lineWidth: 1.25)
        glow(in: &context, at: head, radius: 12, color: amber.opacity(0.75))
        glow(in: &context, at: head, radius: 5, color: sunlight)
        context.fill(disk(at: head, radius: 2.1), with: .color(.white))
    }
}
