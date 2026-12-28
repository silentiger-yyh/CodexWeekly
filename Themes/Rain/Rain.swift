import SwiftUI
import QuartzCore

struct Rain: OrbArtwork {
    var palette: [Color] { [0xe9ffb2, 0x91f5b4, 0x1ac5af, 0xe9ffb2].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x031d21, 0x063739, 0x0b5451, 0x053031], rim: 0x61cda5)
        var pond = context
        pond.clip(to: disk(at: center, radius: 39.5))
        for i in 0..<29 {
            let x = 18 + Double(i * 17 % 67), y = 22 + Double(i * 31 % 71)
            pond.stroke(path([(x, y), (x + Double(2 + i % 8), y)]),
                        with: .color(color(0x93ffdd).opacity(0.17)), lineWidth: 0.55)
        }
        pad(in: &pond, x: 31, y: 37, size: 14)
        pad(in: &pond, x: 59, y: 29, size: 10)
        pad(in: &pond, x: 85, y: 76, size: 8)
        pad(in: &pond, x: 50, y: 39, size: 13)
        for i in -3...3 {
            var petal = pond
            petal.translateBy(x: 47, y: 39)
            petal.rotate(by: .degrees(Double(i) * 24))
            petal.scaleBy(x: 1, y: i == 0 ? 1 : 0.8)
            var shape = Path()
            shape.move(to: .zero)
            shape.addQuadCurve(to: CGPoint(x: 0, y: -11), control: CGPoint(x: -5, y: -5))
            shape.addQuadCurve(to: .zero, control: CGPoint(x: 5, y: -5))
            petal.fill(shape, with: .linearGradient(Gradient(colors: [color(0xbd286b), color(0xff96c0), .white]),
                                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: -11)))
        }
        glow(in: &pond, at: CGPoint(x: 47, y: 38), radius: 4, color: color(0xffdf73))
    }

    private func pad(in context: inout GraphicsContext, x: Double, y: Double, size: Double) {
        var c = context
        c.translateBy(x: x, y: y)
        c.scaleBy(x: size, y: size * 0.51)
        var leaf = Path()
        leaf.move(to: .zero)
        leaf.addArc(center: .zero, radius: 1, startAngle: .radians(0.68), endAngle: .radians(6.6), clockwise: false)
        c.fill(leaf, with: .linearGradient(Gradient(colors: [color(0x9ddd68), color(0x13765c)]),
                                         startPoint: CGPoint(x: -0.6, y: -1), endPoint: CGPoint(x: 0.7, y: 1)))
        for i in 1...11 {
            let a = Double(i) * 0.53 + 0.4
            c.stroke(path([(0, 0), (0.93 * cos(a), 0.93 * sin(a))]),
                     with: .color(.white.opacity(0.29)), lineWidth: 0.032)
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        let pools: [(Double, Double, Double)] = [(39, 72, 0.69), (61, 78, 0.33), (77, 70, 0.12)]
        for (i, pool) in pools.enumerated() {
            let (x, y, phase) = pool
            let duration = 2.7 + Double(i) * 0.37
            let drop = stage.texture(in: CGRect(x: x-1, y: y-6, width: 2, height: 7)) { c in
                c.stroke(path([(x, y - 6), (x, y)]), with: .linearGradient(Gradient(colors: [.clear, .white]),
                    startPoint: CGPoint(x: x, y: y-6), endPoint: CGPoint(x: x, y: y)), lineWidth: 0.85)
            }
            drop.opacity = 0
            stage.loop(drop, "transform.translation.y", values: [35, 0, 0], seconds: duration, phase: phase, times: [0, 0.24, 1])
            stage.loop(drop, "opacity", values: [0, 0.85, 1, 0, 0], seconds: duration, phase: phase, times: [0, 0.1, 0.24, 0.25, 1])
            let ripple = stage.texture(in: CGRect(x: x-16, y: y-6, width: 32, height: 12)) { c in
                for r in [7.0, 11, 15] {
                    let ellipse = CGRect(x: x-r, y: y-r/3, width: 2*r, height: 2*r/3)
                    c.stroke(Path(ellipseIn: ellipse), with: .color(color(0xb8ffec).opacity(r == 15 ? 1 : 0.61)), lineWidth: 0.8)
                }
            }
            ripple.setAffineTransform(CGAffineTransform(scaleX: 0.85, y: 0.85))
            stage.loop(ripple, "transform.scale", values: [0.05, 0.05, 0.72, 1], seconds: duration, phase: phase, times: [0, 0.24, 0.58, 1])
            stage.loop(ripple, "opacity", values: [0, 0, 1, 0], seconds: duration, phase: phase, times: [0, 0.24, 0.32, 1])
        }
    }
}
