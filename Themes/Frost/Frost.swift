import SwiftUI
import QuartzCore

struct Frost: OrbArtwork {
    var palette: [Color] { [0xffffff, 0xaaf3ff, 0x7a9fff, 0xffffff].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x0b172c, 0x182f55, 0x386087, 0x193058], rim: 0x99e4ff, radius: 38)
        for i in 0..<12 {
            let a = Double(i) * .pi / 6
            var facet = Path()
            facet.move(to: point(radius: 16, angle: a))
            facet.addLine(to: point(radius: 36, angle: a - .pi / 12))
            facet.addLine(to: point(radius: 28, angle: a))
            facet.addLine(to: point(radius: 37, angle: a + .pi / 12))
            context.fill(facet, with: .color(color(i.isMultiple(of: 2) ? 0xa5f1ff : 0x819dff).opacity(0.19)))
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        for index in 0...1 {
            let ice = stage.texture { context in
                context.translateBy(x: 56, y: 56)
                context.rotate(by: .degrees(Double(index) * 30))
                context.opacity = index == 0 ? 0.88 : 0.48
                let scale = index == 0 ? 1 : 0.74
                context.scaleBy(x: scale, y: scale)
                for _ in 0..<6 {
                    let ray = path([(0, -24), (0, -47)])
                    context.stroke(ray, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
                    for y in [24.0, 30, 35, 40] {
                        let r = (48 - y) * 0.36
                        let arms = path([(-r, -y-r), (0, -y), (r, -y-r)])
                        context.stroke(arms, with: .color(color(0xb2f7ff)), lineWidth: 0.85)
                        let jewel = path([(0, -y-3), (1.45, -y), (0, -y+3), (-1.45, -y)])
                        context.fill(jewel, with: .color(.white.opacity(0.86)))
                    }
                    let p = CGPoint(x: 0, y: -47)
                    glow(in: &context, at: p, radius: 7, color: color(0x87ddff))
                    context.fill(disk(at: p, radius: 1.2), with: .color(.white))
                    context.rotate(by: .degrees(60))
                }
            }
            let breath = CABasicAnimation(keyPath: "transform.scale")
            breath.fromValue = index == 0 ? 0.87 : 1.08
            breath.toValue = index == 0 ? 1.04 : 0.94
            breath.duration = 3.4
            breath.autoreverses = true
            breath.repeatCount = .infinity
            breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            ice.add(breath, forKey: "breath")
            stage.pulse(ice, from: 0.44, to: 1, seconds: 3.4, phase: 3.4 * Double(index))
        }
    }
}
