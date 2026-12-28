import AppKit
import QuartzCore
import SwiftUI

struct Solar: OrbArtwork {
    private let sunlight = Color(nsColor: rgb(0xffecad))
    private let amber = Color(nsColor: rgb(0xffae3a))
    private let ember = Color(nsColor: rgb(0xf25527))
    var palette: [Color] { [sunlight, amber, ember, sunlight] }

    @MainActor
    func install(in stage: OrbStage) {
        let inner = stage.motion.bounds.insetBy(dx: 25, dy: 25)
        stage.spin(in: inner, seconds: 16, draw: drawCorona)
        stage.spin(in: inner, seconds: 11, clockwise: false, draw: drawEmbers)
        stage.spin(in: stage.motion.bounds, seconds: 9, draw: drawSunrise)
    }

    func drawShell(in context: inout GraphicsContext) {
        glow(in: &context, at: center, radius: 53, color: ember.opacity(0.65))
        let colors = [0x100d17, 0x291321, 0x651f12, 0x31171a, 0x170f16].map { Color(nsColor: rgb($0)) }
        context.fill(disk(at: center, radius: 42),
                     with: .radialGradient(Gradient(colors: colors), center: center, startRadius: 13, endRadius: 42))
        context.stroke(disk(at: center, radius: 42), with: .color(amber.opacity(0.45)), lineWidth: 0.6)
        for index in 0..<60 {
            let angle = Double(index) * .pi / 30
            let major = index.isMultiple(of: 5)
            var tick = Path()
            tick.move(to: point(radius: major ? 37 : 38.8, angle: angle))
            tick.addLine(to: point(radius: 40.6, angle: angle))
            context.stroke(tick, with: .color(sunlight.opacity(major ? 0.9 : 0.42)), lineWidth: major ? 1.2 : 0.65)
        }
    }

    private func drawCorona(in context: inout GraphicsContext) {
        let gradient = GraphicsContext.Shading.conicGradient(
            Gradient(colors: [sunlight, ember.opacity(0.25), amber, ember, sunlight]), center: center)
        for i in 0..<5 {
            var path = Path()
            for j in 0..<160 {
                let a = Double(j) * .pi / 80
                let radius = 26.6 + 2.4 * sin(3*a + Double(i)*0.42) + 0.75 * cos(9*a - Double(i)*0.65)
                let p = point(radius: radius, angle: a)
                if j == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            context.opacity = i == 2 ? 0.95 : 0.36
            context.stroke(path, with: gradient, lineWidth: 0.75)
        }
    }

    private func drawEmbers(in context: inout GraphicsContext) {
        for i in 0..<15 {
            let p = point(radius: 26 + 3 * sin(Double(i)*1.8), angle: Double(i)*2.4)
            glow(in: &context, at: p, radius: 4, color: amber.opacity(0.54))
            context.fill(disk(at: p, radius: i.isMultiple(of: 3) ? 0.9 : 0.45), with: .color(sunlight))
        }
    }

    private func drawSunrise(in context: inout GraphicsContext) {
        let head = point(radius: 42, angle: 0)
        var arc = Path()
        arc.addArc(center: center, radius: 42, startAngle: .radians(-1.6), endAngle: .zero, clockwise: false)
        context.stroke(arc, with: .linearGradient(Gradient(colors: [.clear, amber, sunlight]),
            startPoint: point(radius: 42, angle: -1.6), endPoint: head), lineWidth: 1.25)
        glow(in: &context, at: head, radius: 12, color: amber.opacity(0.75))
        glow(in: &context, at: head, radius: 5, color: sunlight)
        context.fill(disk(at: head, radius: 2.1), with: .color(.white))
    }
}
