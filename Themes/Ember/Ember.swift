import SwiftUI
import QuartzCore

/// Overlapping flame contours interpolate between paths of identical topology.
struct Ember: OrbArtwork {
    var palette: [Color] { [0xffdf75, 0xff692d, 0xfc3220, 0xffdf75].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x160d16, 0x301013, 0x541916, 0x1e1111], rim: 0xf04b28)
        glow(in: &context, at: CGPoint(x: 56, y: 80), radius: 27, color: color(0xf44508).opacity(0.88))
        for i in 0..<15 {
            let x = 25 + i * 29 % 61, y = 32 + i * 7 % 11
            context.fill(disk(at: CGPoint(x: x, y: y), radius: 0.62), with: .color(color(0xff9842)))
        }
    }

    private func flame(_ phase: Double, band: Int) -> CGPath {
        let curve = CGMutablePath()
        curve.move(to: CGPoint(x: 0, y: 0))
        for i in 0...12 {
            let x = Double(i) * 5
            let seed = 2.38 * Double(i) + 1.8 * Double(band)
            let heat = 6 + 7 * abs(sin(seed + phase)) + 3 * cos(seed - 2*phase)
            let height = 8 + heat + 6 * pow((x-30)/30, 2) - Double(band) * 4
            let sway = sin(phase + seed) * 3.5
            curve.addCurve(to: CGPoint(x: x + sway, y: height),
                           control1: CGPoint(x: x - 1, y: 8), control2: CGPoint(x: x - sway, y: height - 4))
        }
        curve.addLine(to: CGPoint(x: 60, y: 0))
        curve.closeSubpath()
        return curve
    }

    @MainActor
    func install(in stage: OrbStage) {
        let fire = CALayer()
        fire.frame = CGRect(x: 26, y: 18, width: 60, height: 76)
        let mask = CAShapeLayer()
        mask.path = CGPath(ellipseIn: CGRect(x: -1, y: 7, width: 62, height: 62), transform: nil)
        fire.mask = mask
        stage.motion.addSublayer(fire)
        let inks = [0xb32d19, 0xff5217, 0xffb52a, 0xffec81]
        for (i, ink) in inks.enumerated() {
            let layer = CAShapeLayer()
            layer.fillColor = rgb(ink).cgColor
            layer.path = flame(0, band: i)
            let morph = CAKeyframeAnimation(keyPath: "path")
            morph.values = (0...20).map { flame(Double($0) * .pi / 10, band: i) }
            morph.duration = 2.7 + Double(i) * 0.2
            morph.repeatCount = .infinity
            layer.add(morph, forKey: "flame")
            fire.addSublayer(layer)
        }
        for i in 0..<12 {
            let spark = stage.texture(in: CGRect(x: 53, y: 53, width: 6, height: 6)) { c in
                glow(in: &c, at: center, radius: 3, color: color(0xff5613))
                c.fill(disk(at: center, radius: 0.72), with: .color(color(0xffdc69)))
            }
            let x = 29 + Double((i*13) % 54)
            let phase = Double(i * 5 % 12) / 12
            spark.position = CGPoint(x: x, y: 35 + phase * 50)
            let duration = 2.6 + Double(i % 4) * 0.64
            stage.loop(spark, "position.y", values: [34, 84], seconds: duration, phase: phase)
            stage.loop(spark, "position.x", values: [x, x+3, x-2, x+2], seconds: duration, phase: phase)
            stage.loop(spark, "opacity", values: [0, 1, 0.22, 0], seconds: duration, phase: phase)
        }
    }
}
