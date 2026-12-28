import SwiftUI
import QuartzCore

struct Storm: OrbArtwork {
    var palette: [Color] { [0xefeaff, 0xb88bff, 0x823cff, 0xefeaff].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x08091d, 0x190f3a, 0x35165b, 0x201338], rim: 0xae73ff)
        for i in 0..<42 {
            let a = Double(i) * 2.4
            let p = point(radius: 29 + 7 * sin(a * 4.9), angle: a)
            let tint = color(i.isMultiple(of: 2) ? 0x6d37db : 0x438cff)
            glow(in: &context, at: p, radius: 8 + 6 * abs(sin(a)), color: tint.opacity(0.48))
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        // Cross-fade localized discharges, never flash the whole surface.
        for i in 0..<4 {
            let arc = stage.texture { c in
                let a = Double(i) * .pi / 2 - 2.45
                var bolt = Path()
                for step in 0...23 {
                    let seed = Double(53 * i + step)
                    let angle = a + 0.066 * Double(step) + 0.035 * sin(seed * 7.3)
                    let radius = 28.5 + 2.9 * sin(seed * seed * 0.87) + 1.6 * cos(seed * 0.65)
                    let p = point(radius: radius, angle: angle)
                    if step == 0 { bolt.move(to: p) } else { bolt.addLine(to: p) }
                    if step % 7 == 4 {
                        var branch = Path()
                        branch.move(to: p)
                        for j in 1...6 {
                            let length = Double(j)
                            let r = radius + (step == 11 ? -1.14 : 2.4) * length
                            branch.addLine(to: point(radius: r, angle: angle + length * 0.03 + 0.06 * sin(length * 2)))
                        }
                        c.stroke(branch, with: .color(color(0xaf77ff).opacity(0.6)), lineWidth: 2)
                        c.stroke(branch, with: .color(.white.opacity(0.87)), lineWidth: 0.55)
                        glow(in: &c, at: p, radius: 9, color: color(0x9456ff))
                    }
                }
                for (width, tint, alpha) in [(6.0, 0x842aff, 0.22), (2.5, 0xad77ff, 0.72), (0.94, 0xf8ecff, 1.0)] {
                    c.stroke(bolt, with: .color(color(tint).opacity(alpha)), style: StrokeStyle(lineWidth: width, lineJoin: .round))
                }
            }
            arc.opacity = i == 0 || i == 2 ? 0.95 : 0.38
            stage.loop(arc, "opacity", values: [0.19, 0.25, 0.95, 0.66, 1, 0.3, 0.19],
                       seconds: 4.8 + Double(i) * 0.36, phase: 0.19 * Double(i),
                       times: [0, 0.17, 0.24, 0.33, 0.39, 0.64, 1])
        }
    }
}
