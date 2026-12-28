import QuartzCore
import SwiftUI

/// A striped sun, block skyline and vanishing grid, drawn on a one-point grid.
struct Sunset: OrbArtwork {
    var palette: [Color] { [0xffe784, 0xff8760, 0xff4596, 0xffe784].map(color) }
    private let heights = [8, 20, 12, 24, 16, 8, 13, 9, 6, 11, 7, 10, 14, 22, 10, 18, 26, 11, 9]

    func drawShell(in context: inout GraphicsContext) {
        let shell = disk(at: center, radius: 40)
        glow(in: &context, at: center, radius: 53, color: color(0xe933c2).opacity(0.62))
        context.fill(shell, with: .linearGradient(
            Gradient(colors: [0x190f42, 0x562785, 0xdf397d, 0xff852a].map(color)),
            startPoint: CGPoint(x: 56, y: 18), endPoint: CGPoint(x: 56, y: 58)))
        var scene = context
        scene.clip(to: shell)
        for i in 0..<30 {
            let x = 19 + (i * 37) % 74, y = 17 + (i * 13) % 23
            scene.fill(Path(CGRect(x: x, y: y, width: 1, height: 1)), with: .color(.white.opacity(0.78)))
        }
        let sun = CGPoint(x: 56, y: 40)
        glow(in: &scene, at: sun, radius: 24, color: color(0xff8a2f))
        var stripes = scene
        stripes.clip(to: disk(at: sun, radius: 13))
        for (y, height) in [(27, 6), (34, 3), (38, 2), (42, 2), (46, 1)] {
            stripes.fill(Path(CGRect(x: 43, y: y, width: 26, height: height)), with: .linearGradient(
                Gradient(colors: [color(0xfff8a0), color(0xff7352)]), startPoint: CGPoint(x: 56, y: 27),
                endPoint: CGPoint(x: 56, y: 47)))
        }

        scene.fill(Path(CGRect(x: 15, y: 51, width: 82, height: 48)), with: .color(color(0x110c32)))
        for (i, h) in heights.enumerated() {
            let x = 18 + i * 4
            scene.fill(Path(CGRect(x: x, y: 62 - h, width: 4, height: h)), with: .color(color(0x1c1043)))
            if h >= 18 {
                scene.fill(Path(CGRect(x: x + 1, y: 59 - h, width: 1, height: 3)), with: .color(color(0x241657)))
            }
        }
        glow(in: &scene, at: CGPoint(x: 56, y: 55), radius: 24, color: color(0x08041d))
        let grid = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [0xff559e, 0x9c40f2, 0x534cff].map(color)),
            startPoint: CGPoint(x: 56, y: 69), endPoint: CGPoint(x: 56, y: 96))
        for i in -7...7 {
            let d = Double(i)
            scene.stroke(path([(56 + 3*d, 69), (56 + 17*d, 96)]), with: grid, lineWidth: 0.55)
        }
        scene.stroke(path([(16, 69), (96, 69)]), with: grid, lineWidth: 1.2)
        context.stroke(shell, with: .color(color(0xe174ff).opacity(0.85)), lineWidth: 0.7)
    }

    @MainActor
    func install(in stage: OrbStage) {
        let road = CALayer()
        road.frame = stage.motion.bounds.insetBy(dx: 16, dy: 16)
        road.cornerRadius = 40
        road.masksToBounds = true
        stage.motion.addSublayer(road)
        for i in 0..<6 {
            let line = CALayer()
            line.backgroundColor = color(0xd35aff).cgColor
            line.bounds = CGRect(x: 0, y: 0, width: 80, height: 0.6)
            let phase = Double(i) / 6
            let depth = (0...24).map { 27 - 2.8 * (pow(10.64, Double($0) / 24) - 1) }
            line.position = CGPoint(x: 40, y: depth[i*4])
            line.opacity = 0.82
            road.addSublayer(line)
            stage.loop(line, "position.y", values: depth, seconds: 8.1, phase: phase)
        }
        for group in 0..<3 {
            let lights = stage.texture { context in
                context.clip(to: disk(at: center, radius: 39))
                for (i, h) in heights.enumerated() where i < 5 || i > 13 {
                    for row in 0..<(h/3) where (row + i) % 3 == group {
                        let window = CGRect(x: 19 + i * 4, y: 64 - h + row * 3, width: 2, height: 1)
                        let tint = [0xff8cdb, 0x84eaff, 0xffb556][group]
                        context.fill(Path(window), with: .color(color(tint)))
                    }
                }
            }
            stage.pulse(lights, from: 0.13, to: 1, seconds: 1.5 + Double(group) * 0.5, phase: Double(group))
        }
    }
}
