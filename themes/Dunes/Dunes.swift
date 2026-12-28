import QuartzCore
import SwiftUI

struct Dunes: OrbArtwork {
    var palette: [Color] { [0xffedac, 0xffb044, 0xd66539, 0xffedac].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        let sky = disk(at: center, radius: 39)
        glow(in: &context, at: center, radius: 52, color: color(0xf38323).opacity(0.46))
        context.fill(sky, with: .linearGradient(
            Gradient(colors: [0x82301b, 0x502022, 0x231221, 0x1b0d16, 0x853d24, 0xe49b42].map(color)),
            startPoint: CGPoint(x: 56, y: 23), endPoint: CGPoint(x: 56, y: 73)))
        var desert = context
        desert.clip(to: sky)
        let sun = CGPoint(x: 63, y: 35.5)
        glow(in: &desert, at: sun, radius: 22, color: color(0xff790d).opacity(0.82))
        desert.fill(disk(at: sun, radius: 6.2), with: .linearGradient(
            Gradient(colors: [color(0xfffac7), color(0xffb837)]),
            startPoint: CGPoint(x: 63, y: 31), endPoint: CGPoint(x: 63, y: 42)))
        desert.stroke(disk(at: sun, radius: 8.1), with: .color(color(0xffce72).opacity(0.51)), lineWidth: 0.45)
        for i in 0..<18 {
            let p = CGPoint(x: 19 + i * 13 % 73, y: 23 + i * i % 22)
            desert.fill(disk(at: p, radius: 0.38), with: .color(color(0xffdf8c).opacity(0.8)))
        }
        dune(in: &desert, start: 74, end: 62, crest: (70, 75), colors: [0xffbe5f, 0xa9411b])
        dune(in: &desert, start: 61, end: 74, crest: (48, 79), colors: [0xffae45, 0xcf5e1d])
        dune(in: &desert, start: 78, end: 66, crest: (81, 82), colors: [0xffdc7a, 0xd06012])
        dune(in: &desert, start: 68, end: 85, crest: (34, 87), colors: [0x964024, 0x491b17])
        dune(in: &desert, start: 88, end: 75, crest: (61, 79), colors: [0x69220d, 0x24131b])
        context.stroke(sky, with: .color(color(0xffc468).opacity(0.75)), lineWidth: 0.7)
    }

    private func dune(in context: inout GraphicsContext, start: Double, end: Double,
                      crest: (Double, Double), colors: [Int]) {
        var ridge = Path()
        ridge.move(to: CGPoint(x: 15, y: start))
        ridge.addCurve(to: CGPoint(x: 97, y: end), control1: CGPoint(x: crest.0, y: crest.1),
                       control2: CGPoint(x: crest.0 + 8, y: end - 3))
        context.stroke(ridge, with: .color(color(0xffdb84).opacity(0.9)), lineWidth: 0.62)
        ridge.addLine(to: CGPoint(x: 97, y: 97))
        ridge.addLine(to: CGPoint(x: 15, y: 97))
        context.fill(ridge, with: .linearGradient(Gradient(colors: colors.map(color)),
                     startPoint: CGPoint(x: 15, y: min(start, end)), endPoint: CGPoint(x: 97, y: max(start, end))))
    }

    private func caravan(in context: inout GraphicsContext) {
        let ink = GraphicsContext.Shading.color(color(0x3a1a17))
        for i in 0..<2 {
            var c = context
            c.translateBy(x: 48 + 11 * Double(i), y: 59 - Double(i))
            c.fill(path([(-3, 0), (-2, -2), (-1, -2.4), (0, -4), (1.6, -2.4), (2, -1.6),
                         (3.1, -4.6), (4.7, -4.5), (5, -3.4), (3.8, -3.5), (3, -1),
                         (2.3, 0.5), (3, 3), (2.4, 3), (1, 0.9), (-1.6, 0.9),
                         (-2.8, 3), (-3.6, 3), (-2.5, 0.5)]), with: ink)
            c.stroke(path([(-1.8, 0.4), (-1.4, 3.2)]), with: ink, lineWidth: 0.55)
            c.stroke(path([(1.8, 0.4), (1.5, 3.2)]), with: ink, lineWidth: 0.55)
            c.stroke(path([(4.8, -3.5), (6.1, -1.4), (8.2, -2)]), with: ink, lineWidth: 0.33)
        }
        context.fill(disk(at: CGPoint(x: 67, y: 54.7), radius: 0.8), with: ink)
        context.fill(path([(67, 55), (68.4, 60), (65.5, 60)]), with: ink)
    }

    @MainActor
    func install(in stage: OrbStage) {
        let travelers = stage.texture(in: stage.motion.bounds.insetBy(dx: 42, dy: 49), draw: caravan)
        travelers.position = CGPoint(x: 56, y: 39)
        let trek = CABasicAnimation(keyPath: "position")
        trek.fromValue = NSValue(point: CGPoint(x: 46, y: 38))
        trek.toValue = NSValue(point: CGPoint(x: 66, y: 40))
        trek.duration = 24
        trek.repeatCount = .infinity
        trek.timeOffset = 11
        travelers.add(trek, forKey: "crossing")
        let haze = CAKeyframeAnimation(keyPath: "opacity")
        haze.values = [0, 1, 1, 0]
        haze.keyTimes = [0, 0.13, 0.87, 1]
        haze.duration = trek.duration
        haze.timeOffset = trek.timeOffset
        haze.repeatCount = .infinity
        travelers.add(haze, forKey: "haze")

        for i in 0..<2 {
            let gust = stage.texture(in: stage.motion.bounds.insetBy(dx: 30, dy: 48)) { context in
                for j in 0..<23 {
                    let n = Double(2 * j + i)
                    let x = 56 + 23 * sin(n * 5.3)
                    let y = 56 + 5 * cos(n * 3.1)
                    let size = j.isMultiple(of: 5) ? 3.8 : 0.6
                    context.stroke(path([(x, y), (x + size, y - size * 0.12)]),
                                   with: .color(color(0xffdd80).opacity(0.78)), lineWidth: 0.4)
                }
            }
            gust.position = CGPoint(x: 56, y: 39)
            let wind = CABasicAnimation(keyPath: "position")
            wind.fromValue = NSValue(point: CGPoint(x: 48, y: 37))
            wind.toValue = NSValue(point: CGPoint(x: 64, y: 40))
            wind.duration = 3.6 + Double(i)
            wind.timeOffset = Double(i) * 1.8
            wind.repeatCount = .infinity
            gust.add(wind, forKey: "wind")
            stage.pulse(gust, from: 0, to: 0.9, seconds: wind.duration / 2, phase: wind.timeOffset)
        }
    }
}
