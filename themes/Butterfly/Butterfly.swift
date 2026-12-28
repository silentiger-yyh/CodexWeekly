import QuartzCore
import SwiftUI

struct Butterfly: OrbArtwork {
    var palette: [Color] { [0x9dfcff, 0x399cff, 0xac82ff, 0x9dfcff].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let shell = disk(at: center, radius: 39)
        glow(in: &context, at: center, radius: 54, color: color(0x4134ff).opacity(0.65))
        context.fill(shell, with: .linearGradient(
            Gradient(colors: [0x251972, 0x13134d, 0x080d2d, 0x231048, 0x792bb5].map(color)),
            startPoint: CGPoint(x: 56, y: 18), endPoint: CGPoint(x: 56, y: 95)))
        var dusk = context
        dusk.clip(to: shell)
        glow(in: &dusk, at: CGPoint(x: 56, y: 35), radius: 21, color: color(0x136efa).opacity(0.64))
        glow(in: &dusk, at: CGPoint(x: 49, y: 79), radius: 14, color: color(0xa031ff).opacity(0.36))
        glow(in: &dusk, at: CGPoint(x: 66, y: 78), radius: 12, color: color(0x126bff).opacity(0.48))
        for i in 0..<36 {
            let a = Double(i) * 2.4
            let p = point(radius: 25 + 5 * sin(a * 3), angle: a)
            dusk.fill(disk(at: p, radius: 0.5 + 0.25 * cos(a * 7)),
                      with: .color(color(i.isMultiple(of: 2) ? 0x7886ff : 0xca7aff)))
        }
        context.stroke(shell, with: .color(color(0xa197ff).opacity(0.72)), lineWidth: 0.65)
    }

    // One iridescent forewing and one rounded hindwing, sharing a hinge.
    private func wing(in context: inout GraphicsContext, side: Double) {
        var c = context
        c.translateBy(x: center.x - side * 8, y: center.y)
        c.scaleBy(x: side, y: 1)
        var outline = Path()
        outline.move(to: CGPoint(x: 0, y: 1))
        outline.addCurve(to: CGPoint(x: 13, y: -7.8), control1: CGPoint(x: 2, y: -4.5),
                         control2: CGPoint(x: 10, y: -7.5))
        outline.addCurve(to: CGPoint(x: 7, y: 1.2), control1: CGPoint(x: 16, y: -7.8),
                         control2: CGPoint(x: 12, y: -0.5))
        outline.addCurve(to: CGPoint(x: 6, y: 7.2), control1: CGPoint(x: 11.2, y: 1.4),
                         control2: CGPoint(x: 9.7, y: 7.5))
        outline.addQuadCurve(to: CGPoint(x: 0, y: 1), control: CGPoint(x: 1.8, y: 8))
        c.fill(outline, with: .radialGradient(
            Gradient(colors: [0x141771, 0x573ffc, 0x13ccff, 0x89fcff, 0x2869ff].map(color)),
            center: CGPoint(x: 1, y: 4), startRadius: 0.5, endRadius: 14))
        c.stroke(outline, with: .color(color(0xa0efff)), lineWidth: 0.5)
        c.clip(to: outline)
        for (x, y) in [(5.0, -6.0), (11, -8), (14, -5), (13, -1), (9, 1), (9, 5), (5, 8)] {
            var vein = Path()
            vein.move(to: CGPoint(x: 0, y: 1))
            vein.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x * 0.64, y: y * 0.18))
            c.stroke(vein, with: .color(color(0x120b69).opacity(0.78)), lineWidth: 0.46)
        }
        for (x, y) in [(12.0, -6.2), (11.3, -4.4), (10, -2.6), (7.8, 3.5), (6.6, 5.2)] {
            c.fill(disk(at: CGPoint(x: x, y: y), radius: 0.51), with: .color(.white))
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        let bounds = stage.motion.bounds
        let torso = OrbStage.image(in: bounds.insetBy(dx: 52, dy: 48)) { context in
            context.fill(Path(ellipseIn: CGRect(x: 55, y: 54, width: 2, height: 8)),
                         with: .color(color(0x66bfff)))
            context.stroke(path([(53, 51), (56, 55), (59, 51)]), with: .color(color(0x7cdeff)), lineWidth: 0.5)
        }
        let sides = [-1.0, 1.0]
        let wings = sides.map { side in
            OrbStage.image(in: bounds.insetBy(dx: 48, dy: 47)) { context in wing(in: &context, side: side) }
        }
        let flights = [(56.0, 76.0, 0.94), (45, 37, 0.4), (65, 34, 0.47)]
        for (i, (x, y, size)) in flights.enumerated() {
            let body = CALayer()
            body.bounds = CGRect(x: 0, y: 0, width: 8, height: 16)
            body.position = CGPoint(x: x, y: y)
            body.contents = torso
            body.setAffineTransform(CGAffineTransform(scaleX: size, y: size))
            stage.motion.addSublayer(body)
            for (j, side) in sides.enumerated() {
                let panel = CALayer()
                panel.bounds = CGRect(x: 0, y: 0, width: 16, height: 18)
                panel.anchorPoint = CGPoint(x: side > 0 ? 0 : 1, y: 0.5)
                panel.position = CGPoint(x: 4 + 0.5 * side, y: 8)
                panel.contents = wings[j]
                body.addSublayer(panel)
                let flap = CAKeyframeAnimation(keyPath: "transform.rotation.y")
                flap.values = [0, 1.16 * side, 0, side, 0]
                flap.keyTimes = [0, 0.18, 0.37, 0.55, 1]
                flap.calculationMode = .cubic
                flap.duration = 1.8 - 0.35 * Double(i)
                flap.repeatCount = .infinity
                panel.add(flap, forKey: "flap")
            }
            let glide = CAKeyframeAnimation(keyPath: "position")
            let span = i == 0 ? 3.2 : 6.0
            let h = i == 0 ? 1.4 : 2.4
            glide.values = [CGPoint(x: x, y: y), CGPoint(x: x + span, y: y - h),
                            CGPoint(x: x, y: y + h), CGPoint(x: x - span, y: y - h), CGPoint(x: x, y: y)]
                .map { NSValue(point: $0) }
            glide.calculationMode = .cubic
            glide.duration = 5.4 + Double(i) * 1.3
            glide.repeatCount = .infinity
            body.add(glide, forKey: "glide")
        }
    }
}
