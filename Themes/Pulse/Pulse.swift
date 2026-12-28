import SwiftUI
import QuartzCore

/// A synthesized rhythm. No microphone, audio playback or audio access.
struct Pulse: OrbArtwork {
    var palette: [Color] { [0x7cfff9, 0x6688ff, 0xfa48dc, 0x7cfff9].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x080a20, 0x14123b, 0x25103a], rim: 0xd05dff)
        let lights = GraphicsContext.Shading.linearGradient(Gradient(colors: Array(palette.prefix(3))),
            startPoint: CGPoint(x: 27, y: 75), endPoint: CGPoint(x: 85, y: 75))
        context.stroke(path([(26, 75), (86, 75)]), with: lights, lineWidth: 0.65)
        for i in 0..<27 {
            let x = 28 + i * 2
            context.fill(Path(CGRect(x: Double(x), y: Double(32 + (i * 7) % 15), width: 0.65, height: 0.65)), with: lights)
        }
        for i in 0..<5 {
            glow(in: &context, at: CGPoint(x: 36 + i*10, y: 75), radius: 13, color: palette[i/2].opacity(0.28))
        }
    }

    @MainActor
    func install(in stage: OrbStage) {
        // A repeating waveform slides under a fixed aperture.
        let trace = stage.texture(in: CGRect(x: 8, y: 27, width: 96, height: 18)) { c in
            for i in 0..<3 {
                var stroke = Path()
                for k in 0...192 {
                    let x = Double(k) / 2
                    let theta = x * .pi / 16 + Double(i) * 0.9
                    let y = 36 + (5 - Double(i)) * sin(theta) * cos(2 * theta)
                    let p = CGPoint(x: x + 8, y: y)
                    if k == 0 { stroke.move(to: p) } else { stroke.addLine(to: p) }
                }
                c.stroke(stroke, with: .color(palette[i].opacity(0.81)), lineWidth: 0.85)
            }
        }
        let aperture = CALayer()
        aperture.frame = CGRect(x: 34, y: 67, width: 44, height: 18)
        let mask = CAGradientLayer()
        mask.frame = aperture.bounds
        mask.startPoint = CGPoint(x: 0, y: 0.5)
        mask.endPoint = CGPoint(x: 1, y: 0.5)
        mask.colors = [NSColor.clear, .black, .black, .clear].map { $0.cgColor }
        aperture.mask = mask
        stage.motion.addSublayer(aperture)
        aperture.addSublayer(trace)
        trace.position = CGPoint(x: 22, y: 9)
        stage.loop(aperture, "opacity", values: [0.8, 1, 0.8], seconds: 4)
        stage.loop(trace, "transform.translation.x", values: [16, -16], seconds: 2.6)

        for i in 0..<19 {
            let x = 29 + Double(i) * 3
            let tint = Color(hue: 0.49 + Double(i) * 0.022, saturation: 0.7, brightness: 1)
            let bar = stage.texture(in: CGRect(x: x - 1.1, y: 62, width: 2.2, height: 26)) { c in
                let bright = Path(roundedRect: CGRect(x: x - 1, y: 63, width: 2, height: 12), cornerRadius: 0.85)
                c.fill(bright, with: .color(tint))
                c.fill(Path(CGRect(x: x - 1, y: 75, width: 2, height: 10)), with: .linearGradient(
                    Gradient(colors: [tint.opacity(0.64), .clear]),
                    startPoint: CGPoint(x: x, y: 75), endPoint: CGPoint(x: x, y: 85)))
            }
            let envelope = 0.8 - 0.45 * abs(x - 56) / 27
            let heights = (0...16).map { n -> Double in
                let t = Double(n) * .pi / 8
                let wave = sin(t * 3 + x * 0.12) * cos(t * 2 + x * 0.68)
                return 0.15 + envelope * abs(wave)
            }
            bar.setAffineTransform(CGAffineTransform(scaleX: 1, y: heights[0]))
            stage.loop(bar, "transform.scale.y", values: heights, seconds: 2.4)
        }
    }
}
