import QuartzCore
import SwiftUI

struct Lantern: OrbArtwork {
    var palette: [Color] { [0xffe1a1, 0xff6044, 0xe83654, 0xffe1a1].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let sky = disk(at: center, radius: 39)
        glow(in: &context, at: center, radius: 52, color: color(0xfa3919).opacity(0.44))
        context.fill(sky, with: .linearGradient(
            Gradient(colors: [0x301330, 0x180f2d, 0x261126, 0x7a2531, 0xff8439].map(color)),
            startPoint: CGPoint(x: 56, y: 19), endPoint: CGPoint(x: 56, y: 79)))
        var scene = context
        scene.clip(to: sky)
        for i in 0..<58 {
            let x = 21 + (i * 19) % 72
            let y = 22 + (i * i * 17) % 55
            scene.fill(disk(at: CGPoint(x: x, y: y), radius: i.isMultiple(of: 6) ? 0.67 : 0.33),
                       with: .color(color(0xffb574).opacity(i.isMultiple(of: 6) ? 0.74 : 0.47)))
        }
        for i in 0..<9 {
            let x = 17.0 + Double(i) * 10
            let y = 74.0 - 4.0 * sin(Double(i) * 2.2)
            scene.fill(path([(x - 9, 78), (x, y), (x + 9, 79), (x, 82)]), with: .color(color(0xa44339)))
        }
        scene.fill(path([(14, 70), (43, 78), (61, 81), (94, 73), (94, 98), (14, 98)]),
                   with: .color(color(0x180f23)))
        temple(in: &scene, x: 37, y: 70, scale: 0.76)
        temple(in: &scene, x: 73, y: 62, scale: 1)
        context.stroke(sky, with: .color(color(0xff996c).opacity(0.77)), lineWidth: 0.65)
    }

    private func temple(in context: inout GraphicsContext, x: Double, y: Double, scale: Double) {
        var c = context
        c.translateBy(x: x, y: y)
        c.scaleBy(x: scale, y: scale)
        let ink = color(0x1f0c1e)
        c.stroke(path([(0, 0), (0, 7)]), with: .color(ink), lineWidth: 0.8)
        for i in 0..<3 {
            let span = 7.0 + Double(i) * 2
            let y = Double(i) * 5 + 6
            var eaves = Path()
            eaves.move(to: CGPoint(x: -span, y: y - 1))
            eaves.addQuadCurve(to: CGPoint(x: 0, y: y - 4), control: CGPoint(x: -span * 0.45, y: y + 1))
            eaves.addQuadCurve(to: CGPoint(x: span, y: y - 1), control: CGPoint(x: span * 0.45, y: y + 1))
            c.stroke(eaves, with: .color(color(0xff9458)), lineWidth: 0.45)
            eaves.addLine(to: CGPoint(x: span - 2, y: y + 1))
            eaves.addLine(to: CGPoint(x: 4, y: y + 1))
            eaves.addLine(to: CGPoint(x: 4, y: y + 5))
            eaves.addLine(to: CGPoint(x: -4, y: y + 5))
            eaves.addLine(to: CGPoint(x: -4, y: y + 1))
            eaves.addLine(to: CGPoint(x: -span + 2, y: y + 1))
            c.fill(eaves, with: .color(ink))
            for dx in [-2.2, 0, 2.2] {
                c.fill(Path(CGRect(x: dx - 0.5, y: y + 1, width: 1, height: 1.3)),
                       with: .color(color(0xffad53)))
            }
        }
    }

    private func lantern(in context: inout GraphicsContext) {
        glow(in: &context, at: center, radius: 11, color: color(0xff5324).opacity(0.84))
        var c = context
        c.translateBy(x: center.x, y: center.y)
        let silk = path([(-4.5, -5), (-3.5, -6.3), (3.5, -6.3), (4.5, -5),
                         (3.8, 2), (2.4, 5.3), (-2.4, 5.3), (-3.8, 2)], closed: true)
        c.fill(silk, with: .linearGradient(
            Gradient(colors: [0xbc162a, 0xf73317, 0xff8c23, 0xffef98].map(color)),
            startPoint: CGPoint(x: 0, y: -6), endPoint: CGPoint(x: 0, y: 5)))
        for s in [-1.0, 1.0] {
            c.stroke(path([(3.2 * s, -6), (2.8 * s, 1.5), (1.6 * s, 5)]),
                     with: .color(color(0xffcc59).opacity(0.72)), lineWidth: 0.4)
        }
        c.fill(Path(ellipseIn: CGRect(x: -2.4, y: 4.8, width: 4.8, height: 1.5)), with: .color(color(0xff9e32)))
        c.fill(disk(at: CGPoint(x: 0, y: 4.6), radius: 0.9), with: .color(.white))
    }

    @MainActor
    func install(in stage: OrbStage) {
        let bounds = stage.motion.bounds.insetBy(dx: 45, dy: 45)
        let paper = OrbStage.image(in: bounds, lantern)
        // Distant lights drift over the temple, closer ones linger overhead.
        let lights = [(47.0, 38.0, 0.4), (45, 76, 0.82), (59, 79, 0.45),
                      (73, 73, 0.65), (83, 48, 0.4), (31, 65, 0.32)]
        for (i, light) in lights.enumerated() {
            let layer = CALayer()
            layer.contents = paper
            let size = 22 * light.2
            layer.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            layer.position = CGPoint(x: light.0, y: light.1)
            stage.motion.addSublayer(layer)
            let height = 26 - abs(light.0 - 56) * 0.42
            let rise = CABasicAnimation(keyPath: "position.y")
            rise.fromValue = 56 - height
            rise.toValue = 56 + height
            rise.duration = 7.4 + Double(i) * 1.3
            rise.repeatCount = .infinity
            rise.timeOffset = rise.duration * (0.18 + 0.15 * Double(i))
            layer.add(rise, forKey: "lift")
            let drift = CABasicAnimation(keyPath: "transform.translation.x")
            drift.fromValue = -2
            drift.toValue = 2
            drift.duration = 1.8 + Double(i) * 0.4
            drift.autoreverses = true
            drift.repeatCount = .infinity
            drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(drift, forKey: "drift")
            let flame = CAKeyframeAnimation(keyPath: "opacity")
            let trough = abs(light.0 - 56) > 22 ? 0.82 : 0.15
            flame.values = [0, 0.85, trough, trough, 1, 0.95, 0]
            flame.keyTimes = [0, 0.13, 0.33, 0.65, 0.77, 0.91, 1]
            flame.duration = rise.duration
            flame.repeatCount = .infinity
            flame.timeOffset = rise.timeOffset
            layer.add(flame, forKey: "flame")
        }
    }
}
