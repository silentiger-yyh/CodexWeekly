import AppKit
import QuartzCore
import SwiftUI

struct Saturn: OrbArtwork {
    var palette: [Color] { [0xdfc8ff, 0xa98aff, 0x89ceff, 0xdfc8ff].map(color) }

    private let tilt = -0.40
    private let inclination = 0.46
    private let planetRadius = 37.5

    func drawShell(in context: inout GraphicsContext) {
        glow(in: &context, at: center, radius: 54, color: color(0x8252f4).opacity(0.6))
        for i in 0..<14 {
            let star = point(radius: 45 + 4 * sin(3.6 * Double(i)), angle: 2.4 * Double(i))
            context.fill(disk(at: star, radius: i.isMultiple(of: 3) ? 0.66 : 0.39),
                         with: .color(color(0xc9bbff).opacity(0.8)))
        }
        rings(in: &context, front: false)
        planet(in: &context)
        rings(in: &context, front: true)
    }

    // Project the ring bands, their shadow and the moon onto one orbital plane.
    private func projection(_ radius: Double) -> CGAffineTransform {
        CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: tilt).scaledBy(x: radius, y: radius * inclination)
    }

    private func arc(radius: Double, front: Bool) -> Path {
        var path = Path()
        path.addArc(center: .zero, radius: 1, startAngle: .radians(front ? 0 : .pi),
                    endAngle: .radians(front ? .pi : 2 * .pi), clockwise: false)
        return path.applying(projection(radius))
    }

    private func rings(in context: inout GraphicsContext, front: Bool) {
        let rim = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [0x9b70ff, 0xf1ebff, 0xcda2ff, 0x7656ca, 0xffc4fe, 0xba9aff, 0xe8f4ff].map(color)),
            startPoint: CGPoint(x: 9, y: 78), endPoint: CGPoint(x: 103, y: 34))
        var band = context
        let bands: [(radius: Double, width: Double, opacity: Double)] = [
            (46, 9, 0.13), (46, 3.5, 0.5), (42, 0.5, 0.55), (44, 0.65, 0.95),
            (46, 1.1, 0.87), (48, 0.65, 1), (50.5, 0.9, 0.94), (54, 0.4, 0.74)
        ]
        for stripe in bands {
            band.opacity = stripe.opacity * (front ? 1 : 0.69)
            band.stroke(arc(radius: stripe.radius, front: front), with: rim, lineWidth: stripe.width)
        }
    }

    private func planet(in context: inout GraphicsContext) {
        let body = disk(at: center, radius: planetRadius)
        let highlight = CGPoint(x: 39, y: 30)
        context.fill(body, with: .radialGradient(
            Gradient(colors: [0xb58cf4, 0x60449e, 0x291c57, 0x100e30, 0x090921].map(color)),
            center: highlight, startRadius: 0, endRadius: 51))
        var surface = context
        surface.clip(to: body)
        surface.translateBy(x: center.x, y: center.y)
        surface.rotate(by: .radians(tilt))
        for index in 0..<16 {
            let y = -34 + Double(index) * 2.5
            var cloud = Path()
            cloud.move(to: CGPoint(x: -38, y: y))
            cloud.addQuadCurve(to: CGPoint(x: 38, y: y - 1),
                               control: CGPoint(x: 0, y: y + 12 + 1.3 * sin(y)))
            let tint = index.isMultiple(of: 3) ? color(0x19103f) : color(0xffd7ff)
            surface.stroke(cloud, with: .color(tint.opacity(index < 9 ? 0.14 : 0.035)),
                           lineWidth: 1 + 0.65 * cos(y))
        }
        surface = context
        surface.clip(to: body)
        surface.stroke(arc(radius: 56, front: true), with: .color(.black.opacity(0.4)), lineWidth: 4)
        context.fill(body, with: .radialGradient(
            Gradient(colors: [.clear, color(0x6738e3).opacity(0.32), color(0xc6a8ff).opacity(0.63)]),
            center: center, startRadius: 28, endRadius: planetRadius))
        context.stroke(body, with: .linearGradient(
            Gradient(colors: [color(0xffedff), color(0x9270fb), color(0x6450ff)]),
            startPoint: highlight, endPoint: CGPoint(x: 77, y: 90)), lineWidth: 0.8)
    }

    @MainActor
    func install(in stage: OrbStage) {
        for (i, angle) in [-2.28, 1.04].enumerated() {
            let sparkle = stage.texture(in: stage.motion.bounds.insetBy(dx: 51, dy: 51)) { context in
                glow(in: &context, at: center, radius: 5, color: color(0x9261ff).opacity(0.87))
                let rays = path([(53, 56), (55.4, 55.4), (56, 52), (56.6, 55.4),
                                 (59, 56), (56.6, 56.6), (56, 60), (55.4, 56.6)])
                context.fill(rays, with: .color(.white))
            }
            sparkle.position = point(radius: 44, angle: -angle)
            stage.pulse(sparkle, from: 0.2, to: 1, seconds: 2.4, phase: 2.4 * Double(i))
        }
        let moon = stage.texture(in: stage.motion.bounds.insetBy(dx: 50, dy: 50)) { context in
            glow(in: &context, at: center, radius: 6, color: color(0xbdcbff).opacity(0.95))
            context.fill(disk(at: center, radius: 2.6), with: .radialGradient(
                Gradient(colors: [.white, color(0xdedaff), color(0x7861cd), color(0x42307b)]),
                center: CGPoint(x: 55, y: 54.8), startRadius: 0.6, endRadius: 4.3))
        }
        let plane = projection(54)
        var positions: [CGPoint] = []
        var visibility: [Double] = []
        for i in 0...120 {
            let phase = Double(i) * .pi / 60 + 0.2
            let point = CGPoint(x: cos(phase), y: sin(phase)).applying(plane)
            let distance = hypot(point.x - center.x, point.y - center.y)
            positions.append(CGPoint(x: point.x, y: stage.motion.bounds.height - point.y))
            // Fade behind the planet on the far half of the orbit.
            visibility.append(sin(phase) > 0 ? 1 : min(1, max(0, (distance - planetRadius + 2) / 4)))
        }
        moon.position = positions[0]
        let orbit = CAKeyframeAnimation(keyPath: "position")
        orbit.values = positions.map { NSValue(point: $0) }
        let occultation = CAKeyframeAnimation(keyPath: "opacity")
        occultation.values = visibility
        let journey = CAAnimationGroup()
        journey.duration = 12
        orbit.duration = journey.duration
        occultation.duration = journey.duration
        journey.animations = [orbit, occultation]
        journey.repeatCount = .infinity
        moon.add(journey, forKey: "orbit")
    }
}
