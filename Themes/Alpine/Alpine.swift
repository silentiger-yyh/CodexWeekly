import QuartzCore
import SwiftUI

/// Three planes of mountains silhouette a cold blue sky. Snow falls at
/// different rates on the two sides of the scene, away from the readout.
struct Alpine: OrbArtwork {
    var palette: [Color] { [0xf1feff, 0x83ecff, 0x5595ff, 0xf1feff].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let sky = disk(at: center, radius: 39)
        glow(in: &context, at: center, radius: 51, color: color(0x508ae9).opacity(0.55))
        context.fill(sky, with: .linearGradient(
            Gradient(colors: [0x0c1638, 0x142654, 0x22558c, 0x85dbee].map(color)),
            startPoint: CGPoint(x: 56, y: 24), endPoint: CGPoint(x: 56, y: 77)))
        var scene = context
        scene.clip(to: sky)
        for i in 0..<52 {
            let p = CGPoint(x: 18 + (i * 31) % 77, y: 18 + (i * i * 13) % 31)
            scene.fill(disk(at: p, radius: i.isMultiple(of: 9) ? 0.7 : 0.34), with: .color(.white.opacity(0.75)))
        }
        let moon = CGPoint(x: 48, y: 34)
        glow(in: &scene, at: moon, radius: 14, color: color(0x97cdff).opacity(0.55))
        var lunar = scene
        lunar.clip(to: disk(at: moon, radius: 6))
        var crescent = disk(at: moon, radius: 6)
        crescent.addEllipse(in: CGRect(x: 45, y: 26, width: 11.5, height: 11.5))
        lunar.fill(crescent, with: .color(color(0xfaffff)), style: FillStyle(eoFill: true))

        let distant = [(12.0, 57.0), (24, 50), (42, 68), (49, 61), (55, 66),
                       (67, 57), (73, 60), (86, 49), (99, 59), (100, 92), (12, 92)]
        scene.fill(path(distant), with: .color(color(0x608fce)))
        peak(in: &scene, x: 27, y: 54, scale: 0.96)
        peak(in: &scene, x: 83, y: 53, scale: 1.05)
        peak(in: &scene, x: 53, y: 68, scale: 0.72)
        for x in [41.0, 68.0] {
            glow(in: &scene, at: CGPoint(x: x, y: 57), radius: 15, color: color(0x031532).opacity(0.8))
        }
        scene.fill(path([(14, 64), (31, 70), (45, 80), (61, 82), (86, 68), (98, 69), (98, 98), (14, 98)]),
                   with: .color(color(0x112958)))
        for i in 0..<32 {
            let x = 18 + Double(i) * 2.5
            let y = 84 - abs(x - 56) * 0.42
            let height = 3.4 + 3.5 * abs(cos(Double(i) * 1.76))
            scene.fill(path([(x - 2, y + 1), (x, y - height), (x + 2, y + 1)]),
                       with: .color(color(0x081634)))
        }
        scene.fill(path([(13, 66), (56, 84), (99, 66), (99, 99), (13, 99)]), with: .color(color(0x081634)))
        context.stroke(sky, with: .color(color(0xabdbff).opacity(0.65)), lineWidth: 0.7)
    }

    private func peak(in context: inout GraphicsContext, x: Double, y: Double, scale: Double) {
        var c = context
        c.translateBy(x: x, y: y)
        c.scaleBy(x: scale, y: scale)
        c.fill(path([(-29, 29), (-11, 12), (-8, 11), (0, 0), (9, 11), (12, 12), (28, 30)]),
               with: .color(color(0x224580)))
        c.fill(path([(0, 0), (9, 11), (12, 12), (26, 28), (8, 19), (5, 12), (5, 17), (0, 7)]),
               with: .color(color(0x4876b5)))
        c.fill(path([(-17, 18), (-11, 12), (-8, 11), (0, 0), (9, 11), (4, 8), (2, 10),
                     (0, 4), (-3, 11), (-3, 8), (-10, 16), (-9, 13)]), with: .color(color(0xd8f6ff)))
    }

    @MainActor
    func install(in stage: OrbStage) {
        for i in 0..<2 {
            let snow = stage.texture(in: stage.motion.bounds.insetBy(dx: 15, dy: 15)) { context in
                for j in 0..<22 {
                    let index = j * 2 + i
                    let p = point(radius: 21 + 12 * abs(sin(Double(index) * 1.35)), angle: Double(index) * 2.4)
                    context.fill(disk(at: p, radius: j.isMultiple(of: 4) ? 0.87 : 0.46), with: .color(.white))
                }
            }
            let fall = CABasicAnimation(keyPath: "transform.translation.y")
            fall.fromValue = 5
            fall.toValue = -5
            fall.duration = i == 0 ? 4.0 : 5.5
            fall.repeatCount = .infinity
            fall.timeOffset = i == 0 ? 0 : 2.75
            snow.add(fall, forKey: "fall")
            stage.pulse(snow, from: 0, to: 1, seconds: fall.duration / 2, phase: fall.timeOffset)
        }
    }
}
