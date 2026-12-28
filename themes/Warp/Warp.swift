import SwiftUI
import QuartzCore

struct Warp: OrbArtwork {
    var palette: [Color] { [0xf1fbff, 0x48c5ff, 0x4464ff, 0xf1fbff].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x070c21, 0x101842, 0x172b6e, 0x071944], rim: 0x3478ff, radius: 37)
        for i in 0..<80 {
            let p = point(radius: 15 + Double(i * 19 % 29), angle: Double(i) * 2.4)
            context.fill(disk(at: p, radius: i.isMultiple(of: 6) ? 0.64 : 0.32), with: .color(.white.opacity(0.65)))
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        for index in 0..<4 {
            let trails = stage.texture { context in
                for j in 0..<12 {
                    let i = index * 12 + j
                    let angle = Double(i) * 2.4
                    let radius = 29 + Double(i * 3 % 10)
                    let end = point(radius: radius, angle: angle)
                    let start = point(radius: radius - 5 - Double(i % 6), angle: angle)
                    var trail = Path()
                    trail.move(to: start)
                    trail.addLine(to: end)
                    let colors: [Color] = [.clear, color(0x3380ff), i % 3 == 0 ? .white : color(0x6ecaff)]
                    context.stroke(trail, with: .linearGradient(Gradient(colors: colors), startPoint: start, endPoint: end),
                                   lineWidth: i.isMultiple(of: 4) ? 1 : 0.6)
                }
            }
            let phase = Double(index) / 4
            let size = 0.69 + 0.75 * phase
            trails.setAffineTransform(CGAffineTransform(scaleX: size, y: size))
            stage.loop(trails, "transform.scale", values: [0.63, 0.9, 1.47], seconds: 1.9, phase: phase)
            stage.loop(trails, "opacity", values: [0, 0.9, 0.9, 0], seconds: 1.9, phase: phase,
                       times: [0, 0.38, 0.65, 1])
        }
        let craft = stage.texture(in: CGRect(x: 61, y: 5, width: 43, height: 47)) { c in
            c.translateBy(x: 83, y: 25)
            c.rotate(by: .degrees(41))
            glow(in: &c, at: CGPoint(x: 0, y: 12), radius: 10, color: color(0xff8020))
            c.fill(path([(-2.5, 7), (0, 20), (2.5, 7)]), with: .color(color(0xff7127)))
            c.fill(path([(-1.5, 7), (0, 16), (1.5, 7)]), with: .color(color(0xfff5a9)))
            c.fill(path([(-3, 0), (-7, 4), (-7, 10), (0, 6), (7, 10), (7, 4), (3, 0)]),
                   with: .color(color(0xf4512e)))
            var ship = Path()
            ship.move(to: CGPoint(x: 0, y: -12))
            ship.addQuadCurve(to: CGPoint(x: 2.5, y: 7), control: CGPoint(x: 7, y: -4))
            ship.addLine(to: CGPoint(x: -2.5, y: 7))
            ship.addQuadCurve(to: CGPoint(x: 0, y: -12), control: CGPoint(x: -7, y: -4))
            c.fill(ship, with: .linearGradient(Gradient(colors: [.white, color(0x9ec3f5)]),
                                              startPoint: CGPoint(x: -3, y: 0), endPoint: CGPoint(x: 4, y: 0)))
            c.fill(disk(at: CGPoint(x: 0, y: -3), radius: 2.45), with: .color(color(0x153b87)))
            c.fill(disk(at: CGPoint(x: -0.5, y: -3.5), radius: 1.43), with: .color(color(0x38c7ff)))
        }
        stage.loop(craft, "transform.translation.y", values: [0, 1.5, 2, 1.5, 0, -1.5, -2, -1.5, 0], seconds: 3.2)
    }
}
