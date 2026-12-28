import AppKit
import QuartzCore
import SwiftUI

struct Aurora: OrbArtwork {
    private static let orbitRadius: CGFloat = 39.5
    private let mint = Color(red: 0.25, green: 1, blue: 0.86)
    private let azure = Color(red: 0.10, green: 0.63, blue: 1)
    private let violet = Color(red: 0.62, green: 0.36, blue: 1)
    var palette: [Color] { [mint, azure, violet, mint] }

    @MainActor
    func install(in stage: OrbStage) {
        // Keep the rotating textures tight around their visible pixels.
        let interior = stage.motion.bounds.insetBy(dx: 25, dy: 25)
        stage.spin(in: interior, seconds: 8, draw: drawGlow)
        stage.spin(in: interior, seconds: 12, clockwise: false) { drawRibbon(in: &$0, shift: 0) }
        stage.spin(in: interior, seconds: 16) { drawRibbon(in: &$0, shift: .pi) }
        // Both heads and tails share one rigid orbit and a single linear clock.
        let orbit = stage.spin(in: stage.motion.bounds, seconds: 4, draw: drawOrbit)
        let starBounds = stage.motion.bounds.insetBy(dx: 51, dy: 51)
        let sparkle = OrbStage.image(in: starBounds, drawSparkle)
        for x in [-Self.orbitRadius, Self.orbitRadius] {
            let star = CALayer()
            star.frame = starBounds.offsetBy(dx: x, dy: 0)
            star.contents = sparkle
            orbit.addSublayer(star)
            stage.rotate(star, seconds: 8, clockwise: false)
            let pulse = CABasicAnimation(keyPath: "transform.scale")
            pulse.fromValue = 0.76
            pulse.toValue = 1.24
            pulse.duration = 1
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            star.add(pulse, forKey: "pulse")
        }
        stage.spin(in: stage.motion.bounds, seconds: 8, clockwise: false, draw: drawParticles)
    }

    func drawShell(in context: inout GraphicsContext) {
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

    private func drawGlow(in context: inout GraphicsContext) {
        context.clip(to: disk(at: center, radius: 30))
        glow(in: &context, at: point(radius: 29, angle: 0), radius: 21, color: mint.opacity(0.56))
        glow(in: &context, at: point(radius: 29, angle: .pi), radius: 24, color: violet.opacity(0.7))
    }

    private func drawRibbon(in context: inout GraphicsContext, shift: Double) {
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

    private func drawOrbit(in context: inout GraphicsContext) {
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

    private func drawSparkle(in context: inout GraphicsContext) {
        var rays = Path()
        for step in 0..<8 {
            let vertex = point(radius: step.isMultiple(of: 2) ? 3.8 : 1.1, angle: Double(step) * .pi / 4)
            if step == 0 { rays.move(to: vertex) } else { rays.addLine(to: vertex) }
        }
        rays.closeSubpath()
        context.fill(rays, with: .color(.white.opacity(0.94)))
        context.fill(disk(at: center, radius: 1.35), with: .color(.white))
    }

    private func drawParticles(in context: inout GraphicsContext) {
        for index in 0..<8 {
            let angle = Double(index) * 2.4
            let radius = Self.orbitRadius + 2.5 * sin(angle * 3)
            let size = 0.75 + 0.35 * sin(Double(index))
            context.fill(disk(at: point(radius: radius, angle: angle), radius: size),
                         with: .color(index.isMultiple(of: 2) ? mint : azure))
        }
    }
}
