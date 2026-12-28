import QuartzCore
import SwiftUI

struct Koi: OrbArtwork {
    var palette: [Color] { [0xa9ffea, 0x29cfce, 0x80caff, 0xa9ffea].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let pond = disk(at: center, radius: 39)
        glow(in: &context, at: center, radius: 53, color: color(0x00c8d3).opacity(0.43))
        context.fill(pond, with: .radialGradient(
            Gradient(colors: [0x041424, 0x053448, 0x087878, 0x05354a].map(color)),
            center: center, startRadius: 11, endRadius: 39))
        var water = context
        water.clip(to: pond)
        for i in 0..<16 {
            let y = Double(i) * 5 + 18
            let shift = 9 * sin(Double(i) * 1.32)
            var wave = Path()
            wave.move(to: CGPoint(x: 16, y: y))
            wave.addCurve(to: CGPoint(x: 96, y: y), control1: CGPoint(x: 45, y: y + shift),
                          control2: CGPoint(x: 67, y: y - shift))
            water.stroke(wave, with: .linearGradient(
                Gradient(colors: [color(0x69fff9).opacity(0.5), .clear, color(0x6efffa).opacity(0.38)]),
                startPoint: CGPoint(x: 13, y: y), endPoint: CGPoint(x: 99, y: y)), lineWidth: 0.55)
        }
        context.stroke(pond, with: .color(color(0x73fff6).opacity(0.75)), lineWidth: 0.7)
    }

    private func fish(in context: inout GraphicsContext, sides: Double) {
        var c = context
        c.translateBy(x: center.x, y: center.y)
        for sign in [-1.0, 1.0] {
            var fin = c
            fin.scaleBy(x: 1, y: sign)
            fin.fill(path([(5, 2), (1, 6.4), (-1.5, 6), (1, 2)]), with: .color(color(0xffdcac).opacity(0.85)))
        }
        var body = Path()
        body.move(to: CGPoint(x: -8, y: -0.6))
        body.addCurve(to: CGPoint(x: 9.5, y: 0), control1: CGPoint(x: 0, y: -4.8), control2: CGPoint(x: 8, y: -5.5))
        body.addCurve(to: CGPoint(x: -8, y: 0.6), control1: CGPoint(x: 8, y: 5.5), control2: CGPoint(x: 0, y: 4.8))
        c.fill(body, with: .linearGradient(Gradient(colors: [0xb2ccd8, 0xfffbdf, 0xffefe0, 0x8fbdcc].map(color)),
                                           startPoint: CGPoint(x: 1, y: -4), endPoint: CGPoint(x: 1, y: 4)))
        c.clip(to: body)
        for (x, y, radius) in [(6.4, 0.0, 2.1), (2, -2.3, 2.6), (0, 1.8, 1.75), (-3.8, 0, 1.2)] {
            c.fill(disk(at: CGPoint(x: x, y: y * sides), radius: radius), with: .color(color(0xff4c17)))
        }
        for y in [-1.95, 1.95] {
            c.fill(disk(at: CGPoint(x: 7.35, y: y), radius: 0.54), with: .color(color(0x29192d)))
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        let tailFrame = stage.motion.bounds.insetBy(dx: 52, dy: 51)
        let fin = OrbStage.image(in: tailFrame) { context in
            let tail = path([(60, 55.4), (53, 51.7), (52, 52.2), (54, 56), (52, 59.8), (53, 60.3), (60, 56.6)])
            context.fill(tail, with: .linearGradient(Gradient(colors: [color(0xfff9e7), color(0xff864a)]),
                         startPoint: CGPoint(x: 52, y: 56), endPoint: CGPoint(x: 60, y: 56)))
        }
        for side in [-1.0, 1.0] {
            let body = stage.texture(in: stage.motion.bounds.insetBy(dx: 45, dy: 48)) { context in
                fish(in: &context, sides: side)
            }
            let tail = CALayer()
            tail.contents = fin
            tail.bounds = CGRect(origin: .zero, size: tailFrame.size)
            tail.anchorPoint = CGPoint(x: 1, y: 0.5)
            tail.position = CGPoint(x: 4, y: 8)
            body.addSublayer(tail)
            let beat = CABasicAnimation(keyPath: "transform.rotation.z")
            beat.fromValue = -0.46
            beat.toValue = 0.46
            beat.autoreverses = true
            beat.duration = 0.38 + 0.04 * side
            beat.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            beat.repeatCount = .infinity
            tail.add(beat, forKey: "tailBeat")
            swim(body, side: side)
        }
        for i in 0..<6 {
            let bubble = stage.texture(in: stage.motion.bounds.insetBy(dx: 53, dy: 53)) { context in
                context.stroke(disk(at: center, radius: i.isMultiple(of: 3) ? 1.75 : 0.9),
                               with: .color(color(0x9affff).opacity(0.85)), lineWidth: 0.5)
                context.fill(disk(at: CGPoint(x: 55.4, y: 55.4), radius: 0.42), with: .color(.white))
            }
            let x = (i.isMultiple(of: 2) ? 29.0 : 83.0) + 1.9 * sin(Double(i))
            bubble.position = CGPoint(x: x, y: Double(48 + (i * 7) % 21))
            let rise = CABasicAnimation(keyPath: "transform.translation.y")
            rise.fromValue = -9
            rise.toValue = 9
            rise.duration = 3.2 + Double(i) * 0.18
            rise.repeatCount = .infinity
            rise.timeOffset = Double(i) * 0.53
            bubble.add(rise, forKey: "rise")
            stage.pulse(bubble, from: 0, to: 1, seconds: rise.duration / 2, phase: rise.timeOffset)
        }
    }

    // Dive slightly underwater at each turn to keep the tips of the
    // tails and fins clear of the large readout.
    private func swim(_ body: CALayer, side: Double) {
        let swim = CAKeyframeAnimation(keyPath: "position")
        let turn = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        let dive = CAKeyframeAnimation(keyPath: "transform.scale")
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        dive.values = [1, 0.54, 1, 0.54, 1]
        fade.values = [1, 0.38, 1, 0.38, 1]
        dive.calculationMode = .cubic
        fade.calculationMode = .cubic
        var points: [CGPoint] = []
        var angles: [Double] = []
        for i in 0...100 {
            let a = Double(i) * .pi / 50
            let x = 56 + 13 * side * sin(a)
            let y = 56 + side * (21 + 2 * cos(a))
            points.append(CGPoint(x: x, y: y))
            var heading = atan2(-5 * sin(a), 11 * cos(a))
            if i > 50 { heading -= 2 * .pi }
            angles.append(heading + (side > 0 ? 0 : .pi))
        }
        body.position = points[0]
        body.setAffineTransform(CGAffineTransform(rotationAngle: angles[0]))
        swim.values = points.map { NSValue(point: $0) }
        turn.values = angles
        for animation in [swim, turn, dive, fade] {
            animation.duration = 8.5 + side
            animation.repeatCount = .infinity
        }
        body.add(swim, forKey: "swim")
        body.add(turn, forKey: "turnAtBank")
        body.add(dive, forKey: "dive")
        body.add(fade, forKey: "underwater")
    }
}
