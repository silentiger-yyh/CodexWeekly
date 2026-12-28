import AppKit
import SwiftUI
import QuartzCore

/// A plan-position indicator with a phosphor afterglow and fixed returns.
struct Sonar: OrbArtwork {
    var palette: [Color] { [0xc2ffd5, 0x41ffc2, 0x00bfa7, 0xc2ffd5].map(color) }
    private var phosphor: Color { color(0x40ffb8) }

    func drawShell(in context: inout GraphicsContext) {
        glow(in: &context, at: center, radius: 52, color: color(0x00bc97).opacity(0.47))
        context.fill(disk(at: center, radius: 40), with: .radialGradient(
            Gradient(colors: [0x02141d, 0x033133, 0x084445, 0x03181f].map(color)),
            center: center, startRadius: 14, endRadius: 39))
        for radius in [10.0, 20, 30, 37, 40] {
            context.stroke(disk(at: center, radius: radius),
                           with: .color(phosphor.opacity(radius == 40 ? 0.65 : 0.29)), lineWidth: 0.55)
        }
        for index in 0..<48 {
            let angle = .pi * Double(index) / 24
            let major = index.isMultiple(of: 12)
            var tick = Path()
            tick.move(to: point(radius: major ? 36.3 : 37.8, angle: angle))
            tick.addLine(to: point(radius: major ? 43 : 39, angle: angle))
            context.stroke(tick, with: .color(phosphor.opacity(major ? 1 : 0.6)), lineWidth: major ? 1.4 : 0.6)
            if index.isMultiple(of: 6) {
                var line = Path()
                line.move(to: point(radius: 12, angle: angle))
                line.addLine(to: point(radius: 30, angle: angle))
                context.stroke(line, with: .color(phosphor.opacity(0.33)),
                               style: StrokeStyle(lineWidth: 0.6, dash: [2, 2]))
            }
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        stage.spin(in: stage.motion.bounds.insetBy(dx: 25, dy: 25), seconds: 5) { context in
            let angle = -0.82
            var wedge = Path()
            wedge.move(to: center)
            wedge.addArc(center: center, radius: 30, startAngle: .radians(angle - 1.6),
                         endAngle: .radians(angle), clockwise: false)
            wedge.closeSubpath()
            let falloff = Gradient(stops: [
                .init(color: phosphor.opacity(0), location: 0.75),
                .init(color: phosphor.opacity(0.12), location: 0.91),
                .init(color: phosphor.opacity(0.56), location: 1)
            ])
            context.fill(wedge, with: .conicGradient(falloff, center: center, angle: .radians(angle)))
            var ray = Path()
            let start = point(radius: 9, angle: angle)
            ray.move(to: start)
            ray.addLine(to: point(radius: 30, angle: angle))
            context.stroke(ray, with: .linearGradient(Gradient(colors: [.clear, phosphor, .white]),
                                                     startPoint: start, endPoint: point(radius: 30, angle: angle)),
                           lineWidth: 1)
        }
        // Each echo peaks just after the sweep passes its bearing.
        let echoes: [(Double, Double)] = [(-1.0, 24), (1.2, 22), (2.64, 27), (3.94, 20)]
        for (i, echo) in echoes.enumerated() {
            let echoLayer = stage.texture(in: stage.motion.bounds.insetBy(dx: 49, dy: 49)) { context in
                glow(in: &context, at: center, radius: 6, color: phosphor.opacity(0.88))
                context.fill(disk(at: center, radius: i == 0 ? 1.6 : 1), with: .color(color(0xe1fff3)))
                context.stroke(disk(at: center, radius: 3.6), with: .color(phosphor.opacity(0.75)), lineWidth: 0.6)
            }
            echoLayer.position = point(radius: echo.1, angle: -echo.0)
            let flash = CAKeyframeAnimation(keyPath: "opacity")
            flash.values = [0.3, 1.0, 0.66, 0.3, 0.3]
            flash.keyTimes = [0, 0.04, 0.23, 0.55, 1]
            flash.duration = 5
            flash.timeOffset = 5 * (1 - (echo.0 + 0.82) / (2 * .pi))
            flash.repeatCount = .infinity
            echoLayer.add(flash, forKey: "echo")
        }
    }
}
